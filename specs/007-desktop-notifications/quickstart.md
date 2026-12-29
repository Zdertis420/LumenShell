# Quickstart: Validate Desktop Notifications

## Prerequisites

Use a test niri session with Quickshell, Go, Qt 6 test tools, a session bus, and `notify-send` or `gdbus`. Use a second output where available. To preserve your normal notification setup, run bus integration tests on a private session bus and desktop checks in a test session.

## Automated checks

```sh
make lint
make test
make build
```

Exercise native service ownership, replacement and close reasons, expiry, full queues, display fit, and all anchors in the live checks below. See the [service](contracts/service.md) and [popup](contracts/popup.md) contracts.

## Live checks

Start Lumen in the test session. Confirm that `scripts/bin/lumen modules show notifications` lists the module as loaded and that the notification service responds on that session bus. Send representative notices:

```sh
notify-send -t 5000 'Timed notice' 'This should expire.'
notify-send -t 0 'Persistent notice' 'Dismiss this explicitly.'
notify-send -u critical 'Critical notice' 'Default expiry should be disabled.'
scripts/bin/lumen modules call notifications focus
```

1. Type in another app while notices arrive. Verify that focus stays there and all text is readable. Validate two presets, light and dark wallpaper palettes, and fallback, including while a popup is visible.
2. Observe timeout, pointer dismissal, and Escape after the focus command. Verify focus restoration after Escape, expiry, sender withdrawal, critical displacement, and geometry shrink that hides a focused notice. Exercise the user-supplied niri binding too.
3. Use a single bus client connection to replace a returned ID with changed content and withdraw both waiting and visible IDs. Observe closure signals and verify replacement retains its stack position and restarts its timeout. Identical replacements may preserve the original deadline.
4. Send ten timed noncritical notices with the default stack size. Check that at most three are visible and each appears once for its full interval. Fill the stack, then send a critical notice and verify that it immediately takes the oldest visible noncritical notice's slot, and that the displaced notice retains its deadline. Repeat with an all-critical stack and verify that the new notice waits. Check invalid settings fall back singly.
5. Try all eight anchors with the bar reserving space. Change offsets and theme values live. Disconnect the preferred output and reconnect it. Confirm fallback and restoration without resetting deadlines.
6. In the test session, start with another service owning the notification name. Confirm Quickshell logs the conflict and claims the name when released. Restart or disable the module and verify its popup surfaces are cleaned up.
7. Change `timerStyle` live between `none`, `text`, `line` and `circle` while a timed notice is visible. Verify the indicator counts down, changing the style preserves the deadline, a changed-content replacement restarts the countdown, and a displaced notice resumes at its remaining time. Persistent notices must have no indicator. Exercise theme colors and timer geometry overrides.

## Record acceptance

Record application send-to-visible timing for 20 isolated notices and the critical displacement trial. Start at application submission and end at the first composited frame showing the target popup. Use a time-correlated screen recording or compositor capture, and record its timing resolution. Record 20 lifecycle trials and close reasons, placement and fallback timing, and the ten-notice burst. Record five first-use trials for finding placement and dismissing a notice. Compare each result with SC-001 through SC-005 in the [spec](spec.md).

Use distinctive fixture text to inspect diagnostics and isolated session directories for content persistence. Verify that the notification service opens no network sockets during delivery and dismissal.
