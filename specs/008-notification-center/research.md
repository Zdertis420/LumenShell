# Research: Notification Center

## Implementation baseline (T001)

- The notification manifest currently requires API 1.3, retains 45 popup settings and exposes `focus`. The registry advertises API 1.3 and the bar's default right list contains sound and battery. The Makefile already discovers `scripts/tests/notifications_*_test.qml`.
- `make build` and `make test` passed with Quickshell 0.3.2 and Qt 6.12.1. The default `make lint` failed at the installed Qt 5 `qmllint` with exit 255. `PATH=/usr/lib/qt6/bin:$PATH make lint` passed with existing QML warnings. No checks were changed.
- Private D-Bus instance on niri, three scale-1 displays (1080×1920 rotated, two 1920×1080 with one rotated), debug logging and test-surface disabled. After a 30-second settle, three 60-second CPU-counter windows and `/proc/<pid>/smaps_rollup` PSS samples gave:

| Sample | CPU (one core) | PSS (KiB) |
|---|---:|---:|
| 1 | 0.0333% | 207732 |
| 2 | 0.0167% | 207736 |
| 3 | 0.0000% | 207744 |
| Median | 0.0167% | 207736 |

Only the measured Quickshell PID was stopped after sampling. Private-bus portal startup emitted warnings about existing desktop mountpoints and unavailable portal/systemd services.

T002: `scripts/tests/smoke.sh --section 20 --verbose` passed on the private bus with a persistent GLib D-Bus client. Observed one native expiry (reason 1) and one sender withdrawal (reason 3). The test invokes IPC by exact Quickshell PID and removes its private directory after stopping that process.

T003–T010: The new Go API, settings and CLI regressions failed against the baseline as expected, as did the QML service-state test before its decoder existed. After implementation, `make build`, `make test` and the expanded settings matrix passed. The private-bus section verified the same API and live bar slot facts across the owner and contribution, native conflict/recovery, unknown when the PID-targeted follower exited, recovery from the category-filtered snapshot, and native expiry/withdrawal. Quickshell requires semicolon-separated logging rules here. The original interface 1.0 probe manifest remains unchanged; the 1.4 contribution is declared only in the isolated test copy.

T011–T018: History model and previous expiry-indicator QML tests passed. The isolated test tree with a 50 ms test-only model probe measured 20 arrivals in 20 ms after the final D-Bus response, verified five changed replacements in place, unread reset and suppression/no replay. 150 additional timed notices closed, with the newest 100 closed records retained and live reductions to 10 and 1 retaining all seven persistent active entries in this trial. A 1200 ms already-started notification expired after 1265 ms including observation delay despite opening the center partway through. The native active cap was reached at 256, the capacity warning contained no fixture content, and module reload returned history and active counts to zero. Unknown replacement and sender withdrawal, identical replacement, and plain markup fixture were also exercised. The smoke section passed.

T019–T025: The new bell manifest/default and clear-snapshot tests initially failed and then passed after implementation. The private-bus smoke test observed bell creation on multiple displays, 20 distinct active native dismissals with exactly one reason-2 close per ID, archived removal with no additional native close, center access while the bar was disabled and notification-module disable/re-enable with the bar still loaded. Quickshell retains native service registration across the module wrapper lifecycle, so the registry gates the observed service state on module loading without discarding still-current native evidence at unload.

T026–T030: Policy matrix and timeout tests passed (including sticky prior suppression, default/zero/positive intervals), as did Go save/reset/failed-write checks. Private-bus smoke verified suppression of five existing visible/waiting notices, 20 ordinary arrivals with DND, five critical arrivals with bypass enabled and five with bypass disabled, suppressed timed expiry and replacement, and ten new ordinary arrivals after disabling DND without replay of the 35 earlier suppressed active notices. The preference was saved explicitly, reset without changing unrelated settings, and reloaded with empty history. Suppressing before insertion into the active queue avoids transient popup stack creation on a burst of silent arrivals.

## Placement, appearance, privacy and regression results

- The pure center geometry tests passed all eight explicit anchors, automatic placement from four edges, undersized area fitting, independent invalid offsets, and named/invoking/focused/primary/available/no-display selection facts. On three actual niri outputs, the private-bus smoke test passed all eight explicit anchors and all twelve combinations of bar edge and style, cross-display bell relocation, named display precedence and unavailable named display fallback even with a bell on another display. Null-screen placement did not reliably select the focused output, so the existing protocol-1 Go modules helper now performs an asynchronous name-only niri focused-output query. Its focused, null, malformed and missing-name unit tests passed.
- Niri reported one Overlay center surface and one Top non-keyboard backdrop on the selected output with outside close enabled, and no backdrop with it disabled. Actual pointer consumption/pass-through, stacking over the bar during a pointer event, replug/all-displays-gone, Escape and application-focus return remain manual acceptance observations. The owner preserves a session scroll anchor across surface recreation.
- Final isolated smoke observed 20 arrivals in 41 ms (50 ms in-process probe cadence), 150 expiries with the newest 100 closed records retained, closed-limit reductions to 10 and 1 while retaining all ten active persistent entries, 10 ordinary and 5 critical timed arrivals while the center was open, no suppressed replay, a 1200 ms started deadline expiring in 1248 ms including observation delay, the active cap and owner reload. Twenty active dismissal trials each reported native reason 2 exactly once. A full private shell restart restored DND with empty history.

| Theme | Minimum center text contrast | Minimum bell contrast |
|---|---:|---:|
| Fallback dark | 5.47 | 7.73 |
| Tokyo Night dark | 6.36 | 7.14 |
| Catppuccin Latte light | 4.91 | 4.91 |
| Matugen wallpaper light | 6.43 | 6.15 |
| Matugen wallpaper dark | 5.48 | 7.75 |
| Matugen dark with appearance overrides/fallback | 5.48 | 10.88 |

The contrast values are computed from the actual live resolved foreground/background pairs, including worst-case alpha backgrounds, not composited pixel measurements. The test exercised all appearance groups using overrides and confirmed named unavailable-font and offset warnings. The private-bus smoke test found none of twenty identifiable privacy fixtures in isolated configuration/cache/state files, shell logs or native diagnostic output. Static network and telemetry guards passed. Network-connection observation remains part of final acceptance.

The final `make test` passed all Go and QML tests, `make build` passed, `gofmt -l` reported no files, `bash -n scripts/tests/smoke.sh` and `git diff --check` passed. `PATH=/usr/lib/qt6/bin:$PATH make lint` passed with Qt/Quickshell metadata warnings; the existing default Qt 5 lint invocation failed at baseline with exit 255. Legacy smoke sections 1–7c and 10–19 passed 398 checks with one outdated expected API 1.3 advertisement. Updating that assertion to 1.4 preserved rejection of the newer manifest; section 7 then passed all 19 checks. Legacy 600 bar-popup and 100 Prism cycle resource checks passed (+0.9% and +0.4% RSS respectively). No existing tests were disabled.

The user explicitly elected to leave the human-dependent acceptance tasks open. These include five first-use participant trials, actual composited-frame timing, physical pointer consumption/pass-through and previous-focus restoration, and physical display disconnect/reconnect observations. Automated resource acceptance is being measured separately in section 20h using the baseline above.

The final privacy smoke rerun also sampled process-owned TCP/UDP socket inodes during all 20 fixture arrivals and after their removal, with no new Internet sockets found. The static network guards passed; short-lived sockets between samples cannot be ruled out by sampling alone.

## Resource acceptance (section 20h)

The measured private-bus test tree used the same resolved baseline settings, three displays and a test-only IPC counts query without a periodic polling timer. Three idle samples after settling:

| Sample | CPU (one core) | PSS (KiB) |
|---|---:|---:|
| 1 | 0.0167% | 202179 |
| 2 | 0.0000% | 208957 |
| 3 | 0.0333% | 208957 |
| Median | 0.0167% | 208957 |

The CPU median equals the starting baseline and is within its permitted 0.5-percentage-point increase. Median PSS increased by 1,221 KiB compared with baseline. Each of the 40 cycles below returned to zero retained entries, wrappers and center/backdrop surfaces before the 30-second settling sample. Layer mapping was measured using the actual niri layer list with a 50 ms polling interval; this is not the first composited frame.

| Cycle | Center layer observed (ms) | Center PSS (KiB) | Module disable/re-enable PSS (KiB) |
|---|---:|---:|---:|
| 1 | 53.1 | 243753 | 235004 |
| 2 | 49.2 | 234161 | 231700 |
| 3 | 51.5 | 239517 | 231628 |
| 4 | 50.5 | 238649 | 231892 |
| 5 | 50.5 | 240901 | 231752 |
| 6 | 51.3 | 238253 | 231124 |
| 7 | 52.2 | 239477 | 231428 |
| 8 | 50.1 | 239929 | 231388 |
| 9 | 50.0 | 239809 | 231484 |
| 10 | 50.8 | 239553 | 231689 |
| 11 | 52.2 | 237805 | 231684 |
| 12 | 52.1 | 234061 | 231293 |
| 13 | 53.8 | 234453 | 231237 |
| 14 | 53.1 | 236393 | 231125 |
| 15 | 50.6 | 235301 | 246521 |
| 16 | 49.4 | 235065 | 255185 |
| 17 | 51.5 | 236537 | 254641 |
| 18 | 51.8 | 237209 | 254717 |
| 19 | 51.9 | 236241 | 254753 |
| 20 | 50.0 | 237217 | 254597 |

Center first-five to last-five median growth was −2,980 KiB, within the 5,120 KiB budget. Module first-five to last-five median growth was +22,965 KiB, which failed the budget. The PSS values were steady until the abrupt step at cycles 15–16. The initial series did not collect private and shared memory breakdowns; the repeated module series collects those fields to distinguish private growth from shared-page accounting.

The second full 20-cycle module series likewise failed (+12,188 KiB), with constant file-backed PSS and a step increase in anonymous/private-dirty memory at cycle 9.

| Cycle | PSS (KiB) | RSS (KiB) | Anonymous PSS (KiB) | File PSS (KiB) | Private dirty (KiB) |
|---|---:|---:|---:|---:|---:|
| 1 | 229105 | 427556 | 177748 | 50669 | 178428 |
| 2 | 229317 | 427768 | 177960 | 50669 | 178640 |
| 3 | 229265 | 427716 | 177908 | 50669 | 178588 |
| 4 | 230045 | 428496 | 178688 | 50669 | 179368 |
| 5 | 229789 | 428240 | 178432 | 50669 | 179112 |
| 6 | 229073 | 427524 | 177716 | 50669 | 178396 |
| 7 | 229277 | 427728 | 177920 | 50669 | 178600 |
| 8 | 229389 | 427840 | 178032 | 50669 | 178712 |
| 9 | 242089 | 440540 | 190732 | 50669 | 191412 |
| 10 | 243193 | 441644 | 191836 | 50669 | 192516 |
| 11 | 242513 | 440964 | 191156 | 50669 | 191836 |
| 12 | 242725 | 441176 | 191368 | 50669 | 192048 |
| 13 | 242501 | 440952 | 191144 | 50669 | 191824 |
| 14 | 242465 | 440916 | 191108 | 50669 | 191788 |
| 15 | 241921 | 440372 | 190564 | 50669 | 191244 |
| 16 | 242565 | 441016 | 191208 | 50669 | 191888 |
| 17 | 242541 | 440992 | 191184 | 50669 | 191864 |
| 18 | 241501 | 439952 | 190144 | 50669 | 190824 |
| 19 | 241273 | 439724 | 189916 | 50669 | 190596 |
| 20 | 241505 | 439956 | 190148 | 50669 | 190828 |

Short diagnostic-only 20-cycle series with two-second settling intervals yielded −173 KiB without the bell and +395 KiB with the bell. Those abbreviated series did not reproduce the longer run's step increase and are not acceptance measurements. The default paths now avoid enumerating installed fonts when no font override requires validation; the full module series will be repeated against this change.

The third full module series, after the font enumeration optimization, failed the 5,120 KiB threshold with +11,958 KiB growth. The anonymous PSS rose at cycles 15–16 while file-backed PSS was stable. Functional smoke, contrast, privacy, Go/QML tests and Qt 6 lint still passed after the optimization.

| Cycle | PSS (KiB) | RSS (KiB) | Anonymous PSS (KiB) | File PSS (KiB) | Private dirty (KiB) |
|---|---:|---:|---:|---:|---:|
| 1 | 227301 | 425596 | 175776 | 50837 | 176456 |
| 2 | 223909 | 425568 | 175748 | 47473 | 176428 |
| 3 | 227447 | 425752 | 175932 | 50827 | 176612 |
| 4 | 227641 | 425936 | 176116 | 50837 | 176796 |
| 5 | 227631 | 425936 | 176116 | 50827 | 176796 |
| 6 | 227523 | 425828 | 176008 | 50827 | 176688 |
| 7 | 227643 | 425948 | 176128 | 50827 | 176808 |
| 8 | 227599 | 425904 | 176084 | 50827 | 176764 |
| 9 | 228443 | 426748 | 176928 | 50827 | 177608 |
| 10 | 228371 | 426676 | 176856 | 50827 | 177536 |
| 11 | 228289 | 426600 | 176780 | 50821 | 177460 |
| 12 | 228069 | 426380 | 176560 | 50821 | 177240 |
| 13 | 228237 | 426548 | 176728 | 50821 | 177408 |
| 14 | 227549 | 425860 | 176040 | 50821 | 176720 |
| 15 | 233885 | 432196 | 182376 | 50821 | 183056 |
| 16 | 239969 | 438280 | 188460 | 50821 | 189140 |
| 17 | 239517 | 437828 | 188008 | 50821 | 188688 |
| 18 | 239333 | 437644 | 187824 | 50821 | 188504 |
| 19 | 239313 | 437624 | 187804 | 50821 | 188484 |
| 20 | 239405 | 437716 | 187896 | 50821 | 188576 |

All three full module series returned the retained-entry, native-wrapper, and surface counts to zero. This demonstrates cleanup of those logical resources. The process-private memory budget remained unmet during the automated acceptance run.

At the end of automated testing, the user elected to leave the failed module-cycle resource gate open. The optional comparative run of the original committed shell was stopped at the user's direction before the cycle series completed, so there is no comparative PSS result and no established cause for the anonymous-memory step. The final implementation's functional suite, smoke section 20, and Qt 6 lint passed after the font-enumeration optimization.

### Acceptance and traceability at the end of automated testing

| Task | Remaining verification |
|---|---|
| T032 | Physical pointer consumption/pass-through, previous-focus and display reconnect observations. |
| T035 | Backdrop/bar pointer-event stacking verification; the surface implementation and live layer assignment passed. |
| T036 | Human-dependent focus restoration and physical display disappearance/restoration, plus direct observation of the scroll anchor through geometry changes. The implementation and automated placement checks passed. |
| T038 | Actual composited-frame timing and the physical input/display trials. Pure geometry and live palette contrast passed. |
| T040 | Module-cycle PSS growth exceeds the +5,120 KiB threshold; the last full series measured +11,958 KiB. Idle CPU, center cycles and privacy observations passed. |
| T042 | Five first-use participant trials, manual input/display and composited-frame observations, and the failed resource gate. |
| T043 | Final conformance sign-off requires the outstanding acceptance evidence. The implementation retains the approved Quickshell-only notification ownership, session history, additive API, existing preference storage and explicit keyboard commands. |

### Owner acceptance (2026-12-29)

After subsequent manual testing, the owner considered the notification center complete and requested all specifications be marked completed. The formerly open tasks have been closed at the owner's direction, including the resource acceptance item. Detailed manual-trial measurements and a passing module-cycle PSS retest were not supplied. The measured resource failure and preceding verification history remain recorded above.

## R1. Native lifetime and identity

**Decision** — Keep the existing `NotificationServer`, `Notice` wrapper, expiry `Timer` and monotonic `ElapsedTimer`. Extend the wrapper to deliver native `closed(reason)` and a coalesced observable-replacement event to the owner. Native reasons `Expired`, `Dismissed` and `CloseRequested` distinguish the three close paths. Give each accepted native object a session-local arrival sequence, independent of the native ID. Capture displayable fields before native destruction; closed records contain plain data only.

**Rationale** — Source inspection and installed Quickshell 0.3.2 QML metadata confirm synchronous native close signaling before removal and property-based updates for tracked replacements. A session-local key prevents native ID reuse or delayed close callbacks from altering another record. Identical replacements retain Feature VII's accepted native limitation.

**Alternatives considered** — A second server, D-Bus observer, persistent native object references for closed rows, and identifying records by native ID alone. All add lifecycle or retention problems. Continue to advertise passive body text only; session history does not require sender actions or persistent-notification capabilities.

[Native server source](https://raw.githubusercontent.com/quickshell-mirror/quickshell/v0.3.2/src/services/notifications/server.cpp) · [NotificationServer API](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Notifications/NotificationServer/)

## R2. Store and unread state

**Decision** — Use notification-local `HistoryStore.qml` owned by `Main.qml`, holding one newest-first `ListModel` with stable sequence keys and an active flag. Active `Notice` objects remain separately owned by Main; history rows contain display data and state only. Insert on accepted arrival, update in place on observable replacement, remove sender-withdrawn and explicitly cleared rows, mark popup-dismissed rows read, and trim only closed rows from the oldest arrival end. Derive unread count and clear a snapshot of keys to preserve later arrivals.

**Rationale** — The confirmed limits are 256 accepted active plus at most 500 closed. A bounded list with incremental changes and virtualized delegates is sufficient. Opening marks all read; arrivals and replacements while open are read; changed replacement while closed becomes unread. Store is destroyed with its module.

**Alternatives considered** — Separate active and archived lists, history in Go, global QML singleton, full model replacement on every change. They complicate ordering, shared state or lifecycle. Retain supplied text in the bounded session list, use visual elision and expansion for large rows, and exercise long-content and repeated reload tests.

## R3. Suppression and expiry

**Decision** — Distinguish popup `displayed`, timing-started and sticky `suppressed` state. When center opens, suppress every active popup and waiting notice. When do-not-disturb or bypass changes, suppress only newly ineligible notices. Mark suppressed before reconciling and clear popup focus before opening center focus. Start timing once when a previously unpresented notice is first suppressed; preserve timers already running. A suppressed notice never becomes popup-eligible again, including on replacement or ending the interruption policy. Changed replacements of visible or already-suppressed notices restart their sender/default interval; ordinary displaced waiting notices preserve Feature VII's deadline semantics. Persistent suppressed notices remain active and clearable.

**Rationale** — Center/silent delivery is intentional presentation for expiry purposes. Separate eligibility from lifetime keeps native expiry reasons and countdown correct while preventing replay and orphaned persistent notices.

**Alternatives considered** — Retaining a suppressed queue for later display, closing suppressed notices immediately, restarting every timer on mode changes, and deriving eligibility solely from the current DND flag. Each violates a confirmed requirement.

## R4. Shared state and bar integration

**Decision** — Add `notifications/bell` to `bar/items`. Use a generic, module-local `api.shared` property on interface 1.4. The registry already gives the same ModuleApi instance to Main and its contributions; publish an owner-scoped facade with live unread count, interruption state, availability and an open/toggle method. Expose reactive `slot.anchorRect` and `slot.backgroundColor` from existing `BarWindow` item geometry and resolved surface color. The bar default right list includes the bell, while explicit user lists remain unchanged. Preserve `slot.popup` contract.

**Rationale** — A shared API object has the same lifetime as the owner. Current `slot.popup.open` owns content lifetime on a particular bar and limits size/placement; the center needs independent invocation, named displays, optional outside-click closing and one owner. Existing bar `originX/Y` plus holder geometry provides the anchor without relying on Wayland global item mapping.

**Alternatives considered** — A process-global singleton, a bar-owned history panel, exposing raw `Modules` to contributions, and one notification module instance per bar. These conflict with module ownership, access boundaries or placement. Interface 1.4 adds members without changing older contracts.

## R5. Service availability without another dependency

**Decision** — Extend the existing registry's `qs log --follow` process to select current `Quickshell.processId` and enable the native notification category's info messages with `--rules`. Map exact registration-start, success and failure messages in `quickshell.service.notifications` to a content-free service state (`unknown`, `available`, `unavailable`). Publish that state via `api.modules.list` for notifications. Native arrivals also establish availability while loaded. On follower disconnection, mark observation unknown; after reconnect, refresh native status from a narrowly filtered log snapshot, rejecting stale snapshots if a newer live event arrived. Keep module failure/disabled state separate from native bus ownership.

**Rationale** — Native 0.3.2 has no QML bus-ownership property, but logs success and competing-owner failures and retries on unregistration. Quickshell's detailed log reader can select the info category even with default console verbosity. Reusing the follower avoids a separate notification bus observer, periodic process polling and a new dependency. Parse only known content-free lifecycle messages; never forward notification contents or read state and never infer healthy state from absence of errors. When observation is unknown, the bell and center say status is unknown while existing delivery continues.

**Verification (2026-12-29)** — Ran an isolated `NotificationServer` on a private session bus with a competing name owner. `qs log --pid <pid> --rules quickshell.service.notifications.info=true` exposed the contention warning; after release, it exposed successful native registration. No notifications were sent. The package reported its pre-existing Qt 6.12.0/6.12.1 build/runtime mismatch.

**Alternatives considered** — Another D-Bus service or library, an external bus command dependency, interpreting a zero unread count as health, and polling. All are unnecessary or unreliable. A future native status property can replace the adapter without changing module behavior. Unknown status remains explicit if the log is unavailable.

[Native registration](https://raw.githubusercontent.com/quickshell-mirror/quickshell/v0.3.2/src/services/notifications/server.cpp) · [Quickshell logging](https://raw.githubusercontent.com/quickshell-mirror/quickshell/v0.3.2/src/core/logging.cpp)

## R6. Position, input and focus

**Decision** — A lazily created center `PanelWindow` uses `ExclusionMode.Normal`, overlay layer, and a panel-only input region. Its bounded content is placed against compositor-provided usable dimensions. Automatic bell placement maps the invoking holder's along-edge center from screen coordinates proportionally into the usable axis, aligns it inward from the corresponding bar edge and clamps. Store invoking screen/edge/rect while open; follow live slot facts while valid. Explicit anchors use the eight-anchor convention. Use a valid named display first. Only with an empty named target may an available invoking bell select its display. Otherwise select the focused available display, then an available primary display if the platform identifies one, then an available compositor-selected display or the first available display. Restore a missing named target when it returns and report the unavailable setting. Delegate to null-screen compositor selection only where live tests verify this ordering; otherwise resolve explicit available-screen facts using native APIs where available. If compositor-specific querying is required, route it through a documented, versioned Go abstraction using the existing asynchronous backend interface. Wayland may have no primary display. Named-screen loss, return and bar removal update placement without rebuilding history. Verify that a missing named target skips the invoking bell. No new runtime dependency or notification backend is required.

For outside-click closing, create a transparent non-keyboard `PanelWindow` with `ExclusionMode.Ignore` on the same display at the top layer behind the overlay center. Its full-output input region consumes a click and requests close; destroy it when the option is off. This covers reserved bar area while open. Other displays have no backdrop. A bell on another display relocates the center when automatic display selection is active. The center deliberately requests keyboard focus on open, handles Escape, and closes by releasing it. Outside-close disabled permits pointer pass-through outside its panel. Test stacking, focus restoration, bar reorientation, display loss and all placement modes on niri, including frame style and rotated displays.

**Rationale** — Existing Prism and notification popups show that a Normal-exclusion overlay receives usable dimensions. A separate transient backdrop allows outside-click coverage without compromising usable-area geometry. Existing `PopupHost.qml` shows a full-output layer and click consumption pattern; its maximum size, style and ownership rules are unsuitable for independent center placement.

**Alternatives considered** — Existing bar popup host unchanged, a full-output center estimating reserved areas, and opaque modal desktop overlays. The selected design keeps the panel inside usable space and enforces configurable outside-click behavior. Normalized along-edge alignment avoids assuming an unreliable global origin.

## R7. Settings, theme and tests

**Decision** — Add center/bell-prefixed settings to notifications manifest using existing nullable style settings and validated enum conventions. Shared resolved style values avoid duplicate independent tokens; semantic roles and contrast calculation enforce readable text. DND toggle uses `api.settings.set` or `reset` for the default and waits for resolved state, reporting failed writes without silently changing the displayed preference. Use Qt Quick Shapes for a theme-colored default bell, with configurable glyph overrides. Add scoped geometry/policy QML tests, Go manifest/config/API regressions and live private-bus niri checks.

**Rationale** — Current manifest contains 45 settings and supports up to 128. Grouped settings in the contract fit that limit. Existing config writer supports override-only saves. Tests cover pure policy and visual bounds without relying on timing-sensitive GUI automation for every case.

**Alternatives considered** — A separate config file, adding DND state to a global core service, and external icon or font dependencies. They duplicate configuration or introduce dependencies. Preserve existing popup appearance settings. Validate alpha overrides against possible backgrounds and fall back per key with content-free diagnostics.
