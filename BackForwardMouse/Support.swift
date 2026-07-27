// MIT License
// Copyright (c) 2021-2026 LinearMouse

import AppKit

enum Scheme {
    enum Buttons {
        enum UniversalBackForward {
            case none
            case both
            case backOnly
            case forwardOnly
        }
    }
}

struct EventTransformerContext {}

protocol EventTransformer {
    func transform(_ event: CGEvent, in context: EventTransformerContext) -> CGEvent?
}

final class MouseEventView {
    private let event: CGEvent

    init(_ event: CGEvent) {
        self.event = event
    }

    var mouseButton: CGMouseButton? {
        let value = event.getIntegerValueField(.mouseEventButtonNumber)
        guard let rawValue = UInt32(exactly: value) else {
            return nil
        }
        return CGMouseButton(rawValue: rawValue)
    }

    var targetPid: pid_t? {
        let pid = pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))
        return pid > 0 ? pid : nil
    }
}

extension pid_t {
    var bundleIdentifier: String? {
        NSRunningApplication(processIdentifier: self)?.bundleIdentifier
    }
}

extension CGMouseButton {
    static let back = CGMouseButton(rawValue: 3)!
    static let forward = CGMouseButton(rawValue: 4)!
}

extension CGEvent {
    private static let gestureCleanupReleaseUserData: Int64 = 0x4745_5354_5552

    var isGestureCleanupRelease: Bool {
        getIntegerValueField(.eventSourceUserData) == Self.gestureCleanupReleaseUserData
    }
}
