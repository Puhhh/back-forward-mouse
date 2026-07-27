// MIT License
// Copyright (c) 2021-2026 LinearMouse

import CoreGraphics
import Foundation
import IOKit
import IOKit.hid

/// Original LinearMouse raw-report workaround for Mi Silent Mouse
/// (VID 0x2717, PID 0x5014). The device declares only three buttons, so macOS
/// never creates CGEvents for its two side buttons.
final class MiSilentMouseMonitor {
    private static let vendorID = 0x2717
    private static let productID = 0x5014
    private static let sideButtonMask: UInt8 = 0x18

    private let onConnectionChanged: (Bool) -> Void
    private var device: IOHIDDevice?
    private var reportBuffer: UnsafeMutablePointer<UInt8>?
    private var reportBufferLength = 0
    private var lastButtonStates: UInt8 = 0
    private var discoveryTimer: Timer?

    init(onConnectionChanged: @escaping (Bool) -> Void) {
        self.onConnectionChanged = onConnectionChanged
    }

    deinit {
        stop()
    }

    func start() {
        guard discoveryTimer == nil else {
            return
        }

        discoverDevice()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.discoverDevice()
        }
        RunLoop.main.add(timer, forMode: .common)
        discoveryTimer = timer
    }

    func stop() {
        discoveryTimer?.invalidate()
        discoveryTimer = nil
        disconnectDevice()
    }

    private func discoverDevice() {
        guard device == nil else {
            return
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IOHIDDevice"),
            &iterator
        ) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        while true {
            let service = IOIteratorNext(iterator)
            guard service != MACH_PORT_NULL else {
                return
            }
            defer { IOObjectRelease(service) }

            guard property(kIOHIDVendorIDKey, of: service) == Self.vendorID,
                  property(kIOHIDProductIDKey, of: service) == Self.productID,
                  let device = IOHIDDeviceCreate(kCFAllocatorDefault, service)
            else {
                continue
            }

            connect(device)
            return
        }
    }

    private func property(_ key: String, of service: io_service_t) -> Int? {
        IORegistryEntryCreateCFProperty(
            service,
            key as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? Int
    }

    private func connect(_ device: IOHIDDevice) {
        let maxReportSize = IOHIDDeviceGetProperty(
            device,
            kIOHIDMaxInputReportSizeKey as CFString
        ) as? Int ?? 8
        let reportBufferLength = min(max(maxReportSize, 8), 64)
        let reportBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: reportBufferLength)

        guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
            reportBuffer.deallocate()
            return
        }

        self.device = device
        self.reportBuffer = reportBuffer
        self.reportBufferLength = reportBufferLength
        lastButtonStates = 0

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(
            device,
            reportBuffer,
            reportBufferLength,
            Self.inputReportCallback,
            context
        )
        IOHIDDeviceRegisterRemovalCallback(device, Self.removalCallback, context)
        IOHIDDeviceScheduleWithRunLoop(
            device,
            CFRunLoopGetMain(),
            CFRunLoopMode.commonModes.rawValue
        )
        onConnectionChanged(true)
    }

    private func disconnectDevice() {
        guard let device else {
            return
        }

        if let reportBuffer {
            IOHIDDeviceRegisterInputReportCallback(
                device,
                reportBuffer,
                reportBufferLength,
                nil,
                nil
            )
        }
        IOHIDDeviceRegisterRemovalCallback(device, nil, nil)
        IOHIDDeviceUnscheduleFromRunLoop(
            device,
            CFRunLoopGetMain(),
            CFRunLoopMode.commonModes.rawValue
        )
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        reportBuffer?.deallocate()
        reportBuffer = nil
        reportBufferLength = 0
        lastButtonStates = 0
        self.device = nil
        onConnectionChanged(false)
    }

    private func handleReport(_ report: UnsafeMutablePointer<UInt8>, length: CFIndex) {
        guard length >= 2 else {
            return
        }

        let buttonStates = report[1] & Self.sideButtonMask
        let toggled = lastButtonStates ^ buttonStates
        guard toggled != 0 else {
            return
        }

        for button in 3 ... 4 where toggled & (1 << button) != 0 {
            postSyntheticButton(
                button: button,
                down: buttonStates & (1 << button) != 0
            )
        }
        lastButtonStates = buttonStates
    }

    private func postSyntheticButton(button: Int, down: Bool) {
        guard let location = CGEvent(source: nil)?.location,
              let mouseButton = CGMouseButton(rawValue: UInt32(button)),
              let event = CGEvent(
                  mouseEventSource: nil,
                  mouseType: down ? .otherMouseDown : .otherMouseUp,
                  mouseCursorPosition: location,
                  mouseButton: mouseButton
              )
        else {
            return
        }

        event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(button))
        event.post(tap: .cghidEventTap)
    }

    private static let inputReportCallback: IOHIDReportCallback = {
        context,
        _,
        _,
        _,
        _,
        report,
        reportLength in
        guard let context else {
            return
        }
        Unmanaged<MiSilentMouseMonitor>
            .fromOpaque(context)
            .takeUnretainedValue()
            .handleReport(report, length: reportLength)
    }

    private static let removalCallback: IOHIDCallback = { context, _, _ in
        guard let context else {
            return
        }
        Unmanaged<MiSilentMouseMonitor>
            .fromOpaque(context)
            .takeUnretainedValue()
            .disconnectDevice()
    }
}
