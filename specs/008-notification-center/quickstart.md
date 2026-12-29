# Quickstart: Validate Notification Center

## Prerequisites and setup

Use Quickshell 0.3.2+, Qt 6 tools, Go and niri as for Feature VII. Use a test desktop session with one and then multiple outputs, a client such as `notify-send` or `gdbus`, and a separate session bus. For frame-latency measurement use a timestamped screen recording/capture with known timing resolution. Keep the normal shell and notification service untouched.

```sh
make lint
make test
make build
```

Run the existing notification and bar acceptance checks as well as the new QML history/placement tests, Go config/manifest/interface tests and the new smoke section. Check the old API 1.0–1.3 compatibility expectations and the active API 1.4 advertisement.

For live testing, enter a private session bus from the test niri session:

```sh
dbus-run-session -- bash
lumen_test_dir=$(mktemp -d)
export LUMEN_CONFIG_FILE="$lumen_test_dir/config.json"
export LUMEN_USER_MODULES_DIR="$lumen_test_dir/modules"
export XDG_CONFIG_HOME="$lumen_test_dir/config"
export XDG_STATE_HOME="$lumen_test_dir/state"
export XDG_CACHE_HOME="$lumen_test_dir/cache"
printf '%s\n' '{"log":{"level":"debug"},"modules":{"test-surface":{"enabled":false}}}' > "$LUMEN_CONFIG_FILE"
qs -p "$PWD" --no-color &
lumen_test_pid=$!
```

Use a separate terminal on the same private bus or run commands in the shell above. Target the exact test instance with `qs ipc --pid "$lumen_test_pid" call lumen moduleCall notifications toggle-center`. In an isolated desktop with a single Lumen instance the normal controller equivalent is `scripts/bin/lumen modules call notifications toggle-center`. At the US2 checkpoint, verify the bell is present by default on the right and explicit custom bar lists remain unchanged. For US1, use the explicit center command instead. Set overrides using the normal configuration file as described in [settings](contracts/settings.md).

## 1. Review history and unread count (SC-001)

- US1: Send 20 distinguishable accepted notices with a mixture of normal/critical urgency and timed/persistent timeouts; keep center closed initially. Measure from the last accepted arrival until all 20 distinct entries are available in the history model (at most one second), with timestamped test-only in-process model observations and no production inspection endpoint. Allow timed notices to expire, then verify one entry per logical notice, newest-first ordering, source, summary, plain text body, time and urgency after timed popups expire. Observe the model unread count before opening. Update five still-active returned IDs with changed text and check in-place updates with one record per notice. A same-content replacement retains the previous native behavior.
- US1: Open center and measure model unread count reaching zero within one second. Send a notice while open; confirm read state updates and no popup appears. Close, send a new notice and confirm unread count changes. Verify pointer popup dismissal leaves history marked read, expiration preserves existing read state and withdrawal removes active entry.
- US1: With a full stack and waiting notices, open center, verify suppression and preserved deadlines, close center and confirm no replay.
- US2: Repeat unread-count transitions and inspect status and counts on all configured bar instances; verify the default bell, explicit custom bar lists and independent keyboard access.

## 2. Clear and native outcomes (SC-002)

US2: Monitor native `NotificationClosed` signals on the private bus (`gdbus monitor --session --dest org.freedesktop.Notifications` or a persistent bus client). Use the same client connection to send/replace/withdraw IDs where appropriate. Perform 20 trials covering expiry, popup dismissal, center clear of active/persistent/queued/suppressed/replaced entries, archived entry clear and sender withdrawal. Verify correct native expiry, user dismissal or sender withdrawal reasons exactly once; archived clear emits no new native closure. Test coincident closure and clear, and clear-all snapshot with a subsequent arrival. Empty state disables clear-all. Disable and re-enable the notification module; verify other bar items remain usable and independent command access works when the owner is loaded, even without the bar. See [lifecycle contract](contracts/lifecycle.md).

## 3. Bounded history and persistence (SC-003)

US1: Set `historyLimit` to 100 and send 150 accepted timed notices (use the open center to suppress popups if needed; keep it closed for unread-count trials). Wait for expiry; verify the newest 100 closed records and correct unread count. Send ten persistent notices, reduce limit to 10, and verify within one second the ten newest closed records and all ten active persistent notices remain accessible. Exercise replacement and limit 1, plus existing 256-active cap refusal with content-free warning. Reload the module and verify empty session history.

US2: Exercise clear-all with the same bounded-history fixtures.

US3: Restart with DND enabled and verify saved preference plus empty history. No persistent notification data should remain.

Final acceptance: Check repeated-cycle cleanup and idle responsiveness using step 7.

## 4. Suppression and critical bypass (SC-004)

- With center closed and DND off, fill the visible stack and add two waiting notices. Enable DND through configuration and verify affected visible/waiting notices disappear within one second, preserve started deadlines and begin intervals for previously waiting timed notices.
- With DND on send 20 ordinary notices (all retained, no popup) and five critical notices with bypass on, then repeat critical trial with bypass off. Check native expiry and zero-timeout persistence. Change DND via center control and check live config, synchronous bells and restart persistence. Turn DND off; no suppressed replay. Send ten new ordinary notices and verify normal delivery.
- With DND off and stack full plus two waiting notices, open center. Every popup is suppressed, started deadlines preserved. With center open send ten ordinary and five critical notices, assert zero popups; then close and verify no replay. Test changed replacement while suppressed and clearing a persistent notice. Verify the existing countdown, replacement, critical displacement and deadline tests outside suppression remain correct.

## 5. Placement, input, and focus (SC-005)

- Measure 20 deliberate open/close trials from first activation to first composited center frame; at least 19 open within 250 ms. Start in an application with keyboard focus; verify passive arrivals and read/DND changes do not steal it. Test bell and `toggle-center`, Escape, close and outside click. With outside-close true, click desktop/reserved bar on panel display and confirm click is consumed, panel closes and focus returns. With false, verify outside pointer passes through and panel stays open. Other display clicks remain interactive. Clicking another bell relocates center in auto mode. Verify the existing popup `focus` command and suppression release focus when center opens.
- Exercise auto placement from all four bar edges and all three bar styles; test eight explicit anchors, offsets, narrow usable areas and small display geometry. Check frame and rotated-output layouts. Panel stays inside usable area. Change width/height/anchor/offset live and preserve scroll anchor. Verify named-screen override, focused-output fallback with focus on each output in turn, primary-output fallback where the platform identifies one, and selection of another available output when neither is available. Verify that an invoking bell on a different display does not override a missing named target. Test disconnect/reconnect, absence of every output (surfaces close), and fallback/restoration within one second where applicable. Record actual compositor selection; if null-screen selection fails the required ordering, verify the explicit fallback implementation.
- Disable/reload bar, remove bell, and use keyboard command; reload/disable notifications and check all surfaces and history are released. Existing bar behavior remains functional. Direct keyboard binding example appears in the module-interface contract.

## 6. Appearance and first-use (SC-006)

With the center open test two presets, light/dark wallpaper-derived palettes and fallback on a fresh instance. Check center and bell text pairs meet 4.5:1 contrast, including badge/control, and updates apply within one second. Exercise every group in the settings contract: role and opacity, per-role fonts, item geometry and icon states, row/center shape, spacing, border, dimensions/placement, and badge. Verify invalid values fall back independently with named warnings; test unavailable font, low contrast and oversized offsets. Check long text expands/wraps, plain markup stays literal, scroll is usable, and empty/unknown/unavailable states are understandable. Record at least four of five first-use participant trials completing open, find, remove, and DND toggle within a minute.

## 7. Privacy, health and recovery (SC-007, FR-014)

- On a fresh private bus claim the notification name using a separate test service before starting Lumen. Verify the bell and center distinguish unavailable from zero unread, the competing owner is left alone, and other bar items work. Release the name and verify recovery status and subsequent delivery. Exercise the filtered log follower retry/unknown case. Test disabling/unloading the owner and re-enabling it.
- Send 20 notices containing distinctive fixture text. Inspect isolated directories and diagnostics for content or read state and verify no notification-induced network connections. Only preference overrides persist. Check content-free status logs do not include titles, bodies, message metadata or read state.
- Measure idle CPU and PSS in equivalent isolated sessions on the same hardware with identical existing settings before the feature (T001 baseline) and after implementation. After 30 seconds settling with no active notices, sample process CPU over 60 seconds and PSS from `/proc/<pid>/smaps_rollup`; take three samples and record medians. Idle CPU must be within 0.5 percentage points of baseline (100% equals one logical CPU). For each of 20 center open/close cycles and 20 notification-module unload/reload cycles, return to the same empty, closed, idle state; sample PSS after 30 seconds settling. Compare the median of cycles 16–20 with cycles 1–5 for each series: the increase must be at most 5 MiB, and the total retained-entry, native-wrapper and surface counts must return to their initial values after each cycle. Record all samples and investigate sustained growth; repeat the series if background activity invalidates measurements.
- Stop only the test shell (`kill "$lumen_test_pid"`), exit the private bus, and remove temporary test files when finished. Record timing method/resolution, counts, reasons, display sizes, contrast results, and any unverified manual observations in research.md before marking acceptance tasks complete.
