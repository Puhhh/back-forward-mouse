# Changelog

All notable changes to this project will be documented in this file.

## [1.0.8] - 2026-07-27

### Fixed

- Preserved native mouse side-button events for VMware Fusion and other applications that do not support macOS navigation-swipe events.

## [1.0.7] - 2026-07-27

### Added

- Added Back and Forward navigation through mouse side buttons.
- Added a macOS status-bar interface with active-state and connected-device status.
- Added dedicated application and menu-bar icons.

### Security

- Limited the event tap to side-button down/up events.
- Requires Accessibility permission only.
