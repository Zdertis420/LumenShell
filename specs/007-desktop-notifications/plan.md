# Implementation Plan: Desktop Notifications

**Branch**: `main` | **Spec**: [spec.md](spec.md)

## Summary

The bundled `notifications` module uses Quickshell's native `NotificationServer` for desktop delivery and closure. QML owns the in-memory popup stack, presentation timers, placement, theme bindings, and focus.

## Technical Context

Quickshell with Qt 6 on Linux Wayland, initially niri. The existing module manifest and override-only settings are sufficient. Test the D-Bus service on a private session bus and the rendered stack on niri. Use the existing lint, build, and test commands and the feature [quickstart](quickstart.md).

## Constitution Check

Principle I permits sufficient built-in Quickshell services. The user's QML-only decision also authorizes a feature-specific exception for the bounded in-memory queue and expiry policy. The exception avoids duplicating the built-in server and introducing a dependency and transport solely for this bounded UI policy. Other Principle I requirements continue to apply. Use shared theme and style tokens, leave keyboard focus with the previous window until the user calls `focus`, and keep notification data in the running session. Verify all anchors, theme contrast, and focus restoration during acceptance.

## Project Structure

- `modules/notifications/module.json`: Settings and command declarations.
- `modules/notifications/Main.qml`: Native service and popup queue.
- `modules/notifications/Notice.qml`: Tracked notice, expiry timer, and native close handling.
- `modules/notifications/NotificationStack.qml`: Placement, clipping, and keyboard focus.
- `modules/notifications/NotificationPopup.qml`: Themed text and dismiss control.
- `docs/notifications.md`: User settings and binding example.
