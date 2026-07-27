// MIT License
// Copyright (c) 2021-2026 LinearMouse

import AppKit

final class StatusItem: NSObject {
    enum State {
        case active
        case needsPermission
        case failed
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let deviceItem = NSMenuItem(title: "Mi Silent Mouse: searching…", action: nil, keyEquivalent: "")

    func install() {
        if let button = item.button {
            let image = NSImage(named: "MenuIcon")
                ?? NSImage(systemSymbolName: "arrow.left.arrow.right", accessibilityDescription: "BackForward Mouse")
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
            button.toolTip = "BackForward Mouse"
        }

        stateItem.isEnabled = false
        deviceItem.isEnabled = false

        let permissionItem = NSMenuItem(
            title: "Open Accessibility Settings",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        permissionItem.target = self

        let quitItem = NSMenuItem(
            title: "Quit BackForward Mouse",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self

        let menu = NSMenu()
        menu.items = [
            stateItem,
            deviceItem,
            .separator(),
            permissionItem,
            .separator(),
            quitItem
        ]
        item.menu = menu
        item.isVisible = true
    }

    func setState(_ state: State) {
        switch state {
        case .active:
            stateItem.title = "Back/Forward is active"
        case .needsPermission:
            stateItem.title = "Accessibility permission required"
        case .failed:
            stateItem.title = "Back/Forward failed to start"
        }
    }

    func setMiSilentMouseConnected(_ connected: Bool) {
        deviceItem.title = connected
            ? "Mi Silent Mouse: connected"
            : "Mi Silent Mouse: not connected"
    }

    @objc private func openAccessibilitySettings() {
        AccessibilityPermission.prompt()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
