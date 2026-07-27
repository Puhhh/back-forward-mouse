// MIT License
// Copyright (c) 2021-2026 LinearMouse

import AppKit

enum EventTapError: LocalizedError {
    case failedToCreate

    var errorDescription: String? {
        "Unable to create the global mouse event tap. Check Accessibility permission."
    }
}

final class GlobalEventTap {
    private let transformer = UniversalBackForwardTransformer(universalBackForward: .both)
    private let eventThread = EventThread()
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var healthTimer: Timer?

    func start() throws {
        guard tap == nil else {
            return
        }

        eventThread.start()
        guard eventThread.performAndWait({ self.installTap() }) == true else {
            eventThread.stop()
            throw EventTapError.failedToCreate
        }
    }

    private func installTap() -> Bool {
        let eventMask = (CGEventMask(1) << CGEventType.otherMouseDown.rawValue)
            | (CGEventMask(1) << CGEventType.otherMouseUp.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: Self.callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        let runLoop = CFRunLoopGetCurrent()
        CFRunLoopAddSource(runLoop, source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.tap = tap
        self.source = source

        let healthTimer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            guard let tap = self?.tap else {
                return
            }
            if !CGEvent.tapIsEnabled(tap: tap) {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
        }
        RunLoop.current.add(healthTimer, forMode: .common)
        self.healthTimer = healthTimer
        return true
    }

    func stop() {
        guard tap != nil else {
            return
        }

        _ = eventThread.performAndWait {
            self.removeTap()
        }
        eventThread.stop()
    }

    private func removeTap() {
        healthTimer?.invalidate()
        healthTimer = nil

        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }

        source = nil
        tap = nil
    }

    private static let callback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }

        let owner = Unmanaged<GlobalEventTap>.fromOpaque(userInfo).takeUnretainedValue()

        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap = owner.tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        default:
            break
        }

        guard let transformed = owner.transformer.transform(event, in: .init()) else {
            return nil
        }
        return Unmanaged.passUnretained(transformed)
    }
}
