// MIT License
// Copyright (c) 2021-2026 LinearMouse

import CoreGraphics
import Foundation

final class UniversalBackForwardTransformer: EventTransformer {
    private static let supportedTargetBundlePatterns = [
        "com.apple.*",
        "com.binarynights.ForkLift*",
        "org.mozilla.firefox",
        "com.operasoftware.Opera",
    ]

    enum Replacement: Equatable {
        case mouseButton(CGMouseButton)
        case navigationSwipe(NavigationSwipeDirection)
    }

    enum NavigationSwipeDirection: Equatable {
        case left
        case right

        var hidDirection: IOHIDSwipeMask {
            switch self {
            case .left:
                return .swipeLeft
            case .right:
                return .swipeRight
            }
        }
    }

    private let universalBackForward: Scheme.Buttons.UniversalBackForward

    init(universalBackForward: Scheme.Buttons.UniversalBackForward) {
        self.universalBackForward = universalBackForward
    }

    static func interestedButtons(for universalBackForward: Scheme.Buttons.UniversalBackForward) -> Set<CGMouseButton> {
        switch universalBackForward {
        case .none:
            return []
        case .both:
            return [.back, .forward]
        case .backOnly:
            return [.back]
        case .forwardOnly:
            return [.forward]
        }
    }

    static func supportsTargetBundleIdentifier(_ bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier else {
            return false
        }

        return supportedTargetBundlePatterns.contains { pattern in
            if pattern.hasSuffix("*") {
                return bundleIdentifier.hasPrefix(String(pattern.dropLast()))
            }
            return bundleIdentifier == pattern
        }
    }

    static func replacement(
        for mouseButton: CGMouseButton,
        universalBackForward: Scheme.Buttons.UniversalBackForward?,
        targetBundleIdentifier: String?
    ) -> Replacement {
        guard let universalBackForward,
              interestedButtons(for: universalBackForward).contains(mouseButton),
              supportsTargetBundleIdentifier(targetBundleIdentifier) else {
            return .mouseButton(mouseButton)
        }

        switch mouseButton {
        case .back:
            return .navigationSwipe(.left)
        case .forward:
            return .navigationSwipe(.right)
        default:
            return .mouseButton(mouseButton)
        }
    }

    @discardableResult
    static func postNavigationSwipeIfNeeded(
        for mouseButton: CGMouseButton,
        universalBackForward: Scheme.Buttons.UniversalBackForward?,
        targetBundleIdentifier: String?
    ) -> Bool {
        guard case let .navigationSwipe(direction) = replacement(
            for: mouseButton,
            universalBackForward: universalBackForward,
            targetBundleIdentifier: targetBundleIdentifier
        ) else {
            return false
        }

        guard let event = GestureEvent(
            navigationSwipeSource: nil,
            direction: direction.hidDirection
        ) else {
            return false
        }

        event.post(tap: .cgSessionEventTap)
        return true
    }

    func transform(_ event: CGEvent, in _: EventTransformerContext) -> CGEvent? {
        if event.isGestureCleanupRelease {
            return event
        }

        let view = MouseEventView(event)
        guard let mouseButton = view.mouseButton else {
            return event
        }

        guard case let .navigationSwipe(direction) = Self.replacement(
            for: mouseButton,
            universalBackForward: universalBackForward,
            targetBundleIdentifier: view.targetPid?.bundleIdentifier
        ) else {
            return event
        }

        switch event.type {
        case .otherMouseDown:
            break
        case .otherMouseUp:
            return nil
        default:
            return event
        }

        GestureEvent(navigationSwipeSource: nil, direction: direction.hidDirection)?
            .post(tap: .cgSessionEventTap)
        return nil
    }
}
