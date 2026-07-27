// MIT License
// Copyright (c) 2021-2026 LinearMouse

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = StatusItem()
    private lazy var miSilentMouseMonitor = MiSilentMouseMonitor { [weak self] connected in
        self?.statusItem.setMiSilentMouseConnected(connected)
    }
    private let eventTap = GlobalEventTap()
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_: Notification) {
        statusItem.install()

        if AccessibilityPermission.enabled {
            startEventTap()
        } else {
            statusItem.setState(.needsPermission)
            AccessibilityPermission.prompt()
            pollForPermission()
        }
    }

    func applicationWillTerminate(_: Notification) {
        permissionTimer?.invalidate()
        miSilentMouseMonitor.stop()
        eventTap.stop()
    }

    private func pollForPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard AccessibilityPermission.enabled else {
                return
            }

            timer.invalidate()
            self?.permissionTimer = nil
            self?.startEventTap()
        }
    }

    private func startEventTap() {
        do {
            try eventTap.start()
            miSilentMouseMonitor.start()
            statusItem.setState(.active)
        } catch {
            statusItem.setState(.failed)
            let alert = NSAlert(error: error)
            alert.messageText = "BackForward Mouse could not start"
            alert.runModal()
        }
    }
}
