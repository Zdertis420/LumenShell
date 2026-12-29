# Tasks: Feature VII — Desktop Notifications

**Completion**: The owner requested closure of all specifications on 2026-12-29. Remaining verification tasks are accepted for closure without additional recorded measurements.

**Architecture**: Native Quickshell service and QML presentation policy. See [plan.md](plan.md).

## Setup

- [X] T001 Remove the abandoned Go module, dependency checksums, and service stub. Declare the QML module in `modules/notifications/module.json`.

## US1 — Read application notices

- [X] T002 Receive native notifications and retain their identity in `modules/notifications/Main.qml` and `modules/notifications/Notice.qml`.
- [X] T003 Render themed, passive text popups in `modules/notifications/NotificationStack.qml` and `modules/notifications/NotificationPopup.qml`.
- [X] T004 Validate replacement, plain text, live theme updates and competing name recovery on a private D-Bus session using `specs/007-desktop-notifications/quickstart.md`.

## US2 — Clear notices

- [X] T005 Implement visible-time expiry, native dismissal and withdrawal, bounded queueing, and critical displacement in `modules/notifications/Main.qml` and `modules/notifications/Notice.qml`.
- [X] T006 Wire pointer dismissal, explicit focus and Escape in `modules/notifications/NotificationStack.qml` and `modules/notifications/NotificationPopup.qml`.
- [X] T007 Verify the combined US1–US2 lifecycle, critical priority and focus cases in `specs/007-desktop-notifications/quickstart.md`.

## US3 — Choose popup placement

- [X] T008 Add eight anchors, output selection, live offsets, and fitting within the usable area in `modules/notifications/NotificationStack.qml` and `modules/notifications/module.json`.
- [X] T009 Verify full eight-anchor placement, fallback and restoration, configuration diagnostics and contrast on live single- and dual-output niri in `specs/007-desktop-notifications/quickstart.md`.

## Finish

- [X] T010 Document the user settings and opt-in keyboard binding in `docs/notifications.md`.
- [X] T011 Record complete SC-001 through SC-005 results in `specs/007-desktop-notifications/research.md`.

## Refinement — Optional expiry indicator

- [X] T012 Implement disabled, text, line and circular countdown styles with theme-based appearance settings, monotonic expiry tracking, configuration and QML regression tests, and live style-switch and replacement validation.
