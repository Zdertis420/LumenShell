# Research: Desktop Notifications

## Native notification service

**Decision** — Honor the user's choice of Quickshell's native `NotificationServer` and implement popup policy in QML. Use the native notification object for replace, withdraw, dismiss and expiry. Quickshell logs name contention and attempts registration again when the other owner leaves. Its QML API does not expose a bus ownership status property.

**Rationale** — Quickshell already implements the desktop notification endpoint. Keeping bounded popup state in the loaded module avoids an external dependency, child lifecycle, and a duplicate notification transport.

**Alternatives considered** — The earlier proposal called for a Go service using Godbus and a module streaming API. Those setup changes were removed, and the QML-only decision supersedes that plan.

[NotificationServer](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Notifications/NotificationServer/) · [Native server implementation](https://github.com/quickshell-mirror/quickshell/blob/v0.3.2/src/services/notifications/server.cpp)

## Presentation and timeout

**Decision** — Track each native notification and start its QML timer when it first joins the rendered stack. Keep the timer with the notice if geometry or a critical arrival hides it. Restart the timeout for replacements observable through native change signals. The server updates a tracked object in place and does not send a new-arrival event for an identical replacement.

**Rationale** — Arrival-based timers shorten the reading time for queued notices. Quickshell 0.3.2 assigns incoming D-Bus milliseconds to `expireTimeout` directly, despite the API documentation describing seconds.

**Alternatives considered** — Timing on receipt, or keeping timers inside transient popup delegates.

**Confirmed 2026-12-28** — The user chose to keep Quickshell's native implementation and accepted the existing deadline for identical replacements. A separate D-Bus observer and Go dependency are unnecessary for this release.

[Native timeout implementation](https://github.com/quickshell-mirror/quickshell/blob/v0.3.2/src/services/notifications/notification.cpp)

## Live verification

On niri with a private D-Bus session, the native server advertised body text, a notice created a layer surface with keyboard interactivity set to none, and the surface disappeared after the notice's 1,500 ms timeout. In a separate check, the explicit focus command switched a persistent popup to exclusive keyboard mode, and a native sender withdrawal removed the surface. Full quickstart acceptance remains open.

## Verification on 2026-12-28

- Go black-box tests passed, including the new notification settings regression. All existing QML unit tests and Go vet checks passed when executed directly. The Make lint wrapper returned exit 255; Qt 6 lint on the notification components returned success with a Quickshell `PanelWindow` creatability warning. Quickshell also reported a Qt 6.12.0 build versus Qt 6.12.1 runtime mismatch.
- On a private session bus, a competing owner retained the notification name until release. Quickshell logged the conflict and acquired the name afterward. The service advertised body text only. Changed-content replacement restarted a 1,500 ms expiry; persistent notices stayed open until withdrawn.
- A ten-notice burst with 400 ms sender timeouts expired in four waves at approximately 0.46–0.47, 0.87, 1.27 and 1.67 seconds from submission. A critical notice preempted a full noncritical stack; a critical arrival waited when every slot was critical. A displaced timed notice expired at its original deadline. Twenty notices in the combined private-bus trials produced one closure event each.
- Live geometry diagnostics confirmed all eight anchors fit within the bar-reserved usable area on a configured display. Explicit output changes, fallback for a nonexistent output, and restoring a valid named output succeeded. Invalid offsets, unavailable fonts, inadequate text contrast and an unavailable output produced key-specific warnings. Notification fixture contents were absent from diagnostics.
- T004 completed. The native service advertised only body support; all three notification text bindings use `Text.PlainText`, including the body of the live markup fixture. A persistent popup updated after switching presets and wallpaper modes within the 900 ms observation intervals. Text contrast ratios were 12.14 (Catppuccin Mocha), 11.14 (Tokyo Night), 6.57 (Catppuccin Latte), 14.32 (dark wallpaper) and 16.38 (light wallpaper). On a fresh instance with a missing wallpaper the fallback palette produced 14.41. When a previous working palette exists, the shared theme service retains it on a later wallpaper failure as designed.
- Passive delivery preserved the previous window's focus. The explicit `focus` command switched the surface to exclusive keyboard mode; Escape produced exactly one dismissal outcome, removed the layer surface and restored the previous window's focus.
- These are partial acceptance results. Composited-frame latency, physical output unplug/reconnect, visual review, pointer dismissal and the remaining focus-restoration cases, and five first-use participant trials remain open.

## Optional expiry indicator

The countdown reads Quickshell's monotonic `ElapsedTimer`, restarted alongside the existing expiry timer. Visual updates run only while a timed notice is displayed and an indicator style is enabled. The duration is unchanged when the style changes or when a previously shown notice returns from the queue.

The Go settings suite and QML indicator tests passed. On a private session bus, a 2.7-second notification expired after 2.78 seconds while switching through all four styles. A changed-content replacement restarted its timeout, and a 1.4-second notice displaced by a critical arrival expired after 1.47 seconds following its return to the visible stack. The live log contained no QML errors. Visual review remains part of quickstart step 7.

A separate native-service probe sampled the remaining-time value on a seven-second notice. It decreased from 6,700 to 6,300 ms, continued to 5,588 ms after hiding and showing the notice, then to 4,959 ms after disabling and enabling the indicator. A changed replacement reset the value to 6,843 ms at the next sample. A persistent notification reported zero duration and remaining time, with its visual refresh timer stopped.
