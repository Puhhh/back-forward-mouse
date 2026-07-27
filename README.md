# BackForward Mouse

A minimal macOS status bar app for Universal Back and Forward navigation with mouse side buttons. Current version: **1.0.7**.

- Side button `3`: Back
- Side button `4`: Forward

The app uses LinearMouse's original CGEvent tap on a dedicated `EventThread`. For Mi Silent Mouse (`VID 0x2717`, `PID 0x5014`), it also uses the original `GenericSideButtonHandler` raw input report workaround because the device declares only three buttons.

## Permissions

Only Accessibility permission is required. Enable **BackForward Mouse** in **System Settings > Privacy & Security > Accessibility**.

Restart the app after granting access.

## Build

```sh
xcodebuild \
  -project BackForwardMouse.xcodeproj \
  -scheme BackForwardMouse \
  -configuration Release \
  -derivedDataPath .build/BackForwardMouse \
  build
```

Built app:

```text
.build/BackForwardMouse/Build/Products/Release/BackForward Mouse.app
```

## Replacing an ad-hoc build

After replacing the ad-hoc signed app, macOS may treat it as a new build. Remove the old **BackForward Mouse** entry from Accessibility, add or enable the new app there, then relaunch it.

## Attribution and license

BackForward Mouse is based on [LinearMouse](https://github.com/linearmouse/linearmouse) and preserves its Universal Back/Forward implementation. See [LICENSE](LICENSE).
