---

description: "Implementation tasks for Feature VIII — Notification Center"
---

# Tasks: Feature VIII — Notification Center

**Completion**: The owner accepted the notification center after manual testing and requested closure of all specifications on 2026-12-29. The previously failed module-cycle PSS criterion is retained in [research.md](research.md) as an accepted limitation; completion does not assert a passing resource retest.

**Input**: Design documents from `specs/008-notification-center/`.

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md).

**Tests** — The specification and constitution require policy, integration and acceptance tests. Write each phase's regression tests before its implementation, observe the expected failure, preserve unrelated existing coverage, and rerun them at the checkpoint. Live measurements and manual trials are acceptance tasks; record actual results before checking them off.

**Organization** — User stories in priority order, with shared groundwork first. The approved Quickshell-only design retains native notification ownership. There is no new notification backend or runtime dependency.

## Format: `[ID] [P?] [Story] Description`

- `[P]` identifies independent, nonconflicting file work that can be performed together after its dependencies are complete.
- `[US1]` through `[US4]` identify the relevant user story. Shared and final tasks have no story label.
- Each task has exact repository-relative source, test or documentation paths. Check the box only after the stated work is complete and verified.

## Path Conventions

The existing shell uses `modules/notifications/`, `modules/bar/`, `singletons/`, `scripts/src/lumen/`, `scripts/tests/` and `docs/`. Do not create a new project or notification service. Follow the [planned source structure](plan.md#source-code-repository-root) and [constitution](../../constitution.md).

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Establish a clean validation baseline and isolated test session.

- [X] T001 Verify the existing `modules/notifications/module.json`, `modules/bar/module.json`, `singletons/Modules.qml`, and `Makefile` baseline against the plan; run the existing build/lint/Go/QML checks, identify pre-existing toolchain failures without weakening checks, and record baseline results and the three idle CPU/PSS samples specified in quickstart step 7 in `specs/008-notification-center/research.md`.
- [X] T002 Prepare an isolated notification-center smoke section in `scripts/tests/smoke.sh` using the private D-Bus/config/instance setup from `specs/008-notification-center/quickstart.md`; use exact Quickshell PID targeting, a sender that can observe native close reasons, cleanup limited to the test process and directories, and content-free observations. Verify `Makefile` already discovers `scripts/tests/notifications_*_test.qml`.

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Add the versioned shared state and bar geometry contract, observable native-service availability, and validated configuration keys. Preserve existing module callers and Feature VII behavior.

### Regression tests first

- [X] T003 [P] Extend `scripts/tests/module_api_usage_test.go` to cover interface 1.4 documentation and add module-owned shared-object and slot anchor/background contract coverage using `scripts/tests/fixtures/modules/api-probe/Main.qml` and the relevant interface tests in `scripts/tests/modules_settings_limit_test.go`; preserve tests accepting older manifests and rejecting newer ones on older runtimes. Update only the actual new advertised interface expectation in `scripts/tests/smoke.sh` (existing sections 1–5).
- [X] T004 [P] Extend `scripts/tests/notifications_settings_test.go` with the full new settings matrix in `specs/008-notification-center/contracts/settings.md`, including defaults, ranges, nullable typography, role enums, valid/invalid anchor and offset values, history limit, override-only DND save/reset, and 121 total settings within the 128-setting limit. Reuse config write coverage in `scripts/tests/config_write_test.go` and preserve existing popup settings tests.
- [X] T005 [P] Add content-free service-state transition tests in `scripts/tests/notifications_service_status_test.qml` for exact start/conflict/success events, unknown on follower loss, stale snapshot rejection and unrelated log lines; extend `scripts/tests/controller_show_test.go` for the optional safe `notificationServiceState` field and unchanged older records.

### Foundational implementation

- [X] T006 Extend `singletons/ModuleApi.qml` with nullable module-local `api.shared` owned by the loaded module, and `singletons/Modules.qml` with interface version 1.4. Preserve same-API delivery for contributions and owner teardown ordering. Document the additive interface and older compatibility in `docs/module-api.md` with `specs/008-notification-center/contracts/module-api-1.4.md` as its contract.
- [X] T007 Implement the content-free native registration state decoder in `singletons/NotificationServiceStatus.js` and integrate it into the existing PID-targeted log follower in `singletons/Modules.qml`; enable the native notification info category, handle contention/recovery/unknown and bounded category-only snapshot resync after follower loss without re-attributing old runtime errors. Expose optional `notificationServiceState` through `api.modules.list` and render it safely in `scripts/src/lumen/main.go`; preserve existing runtime attribution and module-state semantics.
- [X] T008 [P] Extend `modules/bar/BarWindow.qml` with reactive `slot.anchorRect` and `slot.backgroundColor`, reusing the existing holder-plus-panel-origin calculation, returning null when hidden/dropped/staged, and publishing the resolved surface color for each bar style. Preserve existing `slot.popup` behavior and document the new members in `docs/bar.md`.
- [X] T009 [P] Add all 76 settings from `specs/008-notification-center/contracts/settings.md` to `modules/notifications/module.json`, using nullable shared tokens, existing role/weight enums and range validation. Set the notification module's API requirement to 1.4, retaining `focus` and all existing popup keys. Declare the new command and contribution in their implementation phases once their handlers/files exist.
- [X] T010 Run new foundational tests in `scripts/tests/notifications_service_status_test.qml`, `scripts/tests/notifications_settings_test.go`, `scripts/tests/controller_show_test.go`, and `scripts/tests/module_api_usage_test.go`; verify isolated native conflict/recovery and older API compatibility with `scripts/tests/smoke.sh`, and record results in `specs/008-notification-center/research.md`.

**Checkpoint** — Validated 1.4 interface, configuration and availability groundwork. Existing notification and bar behavior still works.

---

## Phase 3: User Story 1 — Review missed notifications (Priority: P1) — MVP

**Goal**: Accept notices through the existing native server, maintain bounded active/closed history and unread state, and open one readable center by command. Open center suppresses all current/new popups without replay.

**Independent Test**: From a private bus, send 20 accepted notices, allow timed popups to expire, replace five retained active notices, and open the center through `toggle-center`. Confirm one row per notice, newest-first order, read/unread transitions, closed-history limit preserving active notices, and suppression of visible, queued and incoming notices while open.

### Tests for User Story 1

- [X] T011 [P] [US1] Create `scripts/tests/notifications_history_test.qml` covering sequence identity, newest-first insertion, in-place changed replacement, native close reasons, unread transitions, closed-limit eviction by arrival order, limit reduction, preservation of all active records, and teardown as defined in `specs/008-notification-center/data-model.md` and `contracts/lifecycle.md`.
- [X] T012 [P] [US1] Add history/suppression assertions to the private-bus section in `scripts/tests/smoke.sh` for SC-001 (including the measured one-second ingestion target), the US1 closed-limit cases of SC-003 and center-open cases of SC-004, using test-only model observations without a production inspection endpoint. Include unknown replacement IDs, identical replacements, long/markup content, preserved started deadlines, no replay, persistent notices and ordinary popup regression.

### Implementation for User Story 1

- [X] T013 [US1] Create `modules/notifications/HistoryStore.qml` with an owner-local newest-first `ListModel`, plain snapshot fields, session sequence keys, incremental update/close/remove operations, derived unread/closed counts and closed-only trimming (1–500). Implement add, changed replacement, mark-all-read, expiry/dismissal retention and sender-withdrawal removal without native references in rows.
- [X] T014 [US1] Extend `modules/notifications/Notice.qml` with stable sequence, separate timing-started/displayed/sticky-suppressed state, coalesced observable replacement notification, native `closed(reason)` forwarding and final snapshot handoff. Preserve native timer/countdown behavior and ordinary displaced deadlines; start expiry only once on first display or suppression, restart for changed visible/suppressed replacements, and ensure close releases timer references.
- [X] T015 [P] [US1] Create `modules/notifications/HistoryRow.qml` rendering plain source, summary, body, timestamp, urgency, read and active state using theme/style values, with wrapping, configurable preview and explicit expand/collapse; preserve list usability for short screens and long/missing content.
- [X] T016 [US1] Create `modules/notifications/NotificationCenter.qml` as a lazy overlay with scrollable virtualized history rows, readable empty/unavailable/unknown states and header close/Escape action. Provide a usable top-right default view with ordinary shared theme/style values, release focus on close and retain the history across view destruction. Full user-configurable placement/look and optional backdrop are completed in US4.
- [X] T017 [US1] Integrate the owner-local store, native wrapper callbacks, active capacity and center lifecycle in `modules/notifications/Main.qml`; publish a reactive `api.shared` facade, derive safe availability, mark rows read on open, suppress all current/new notices while center open, preserve started deadlines and reject replay after close. Add guarded `toggle-center` to `modules/notifications/module.json` and handle no-display, unload, existing popup-focus release and one-center invariant. Ensure `modules/notifications/NotificationStack.qml` presents only eligible notices and does not restart already started deadlines.
- [X] T018 [US1] Run `scripts/tests/notifications_history_test.qml`, existing `scripts/tests/notifications_indicator_test.qml`, and the history private-bus section of `scripts/tests/smoke.sh` using only the US1 checks in quickstart steps 1 and 3. Validate SC-001 and closed-history portions of SC-003 plus the center suppression/no-replay lifecycle; record measured results in `specs/008-notification-center/research.md`.

**Checkpoint** — History and center work with keyboard invocation independently of the bar, and the original popup feature continues working when center is closed.

---

## Phase 4: User Story 2 — Find and clear notifications (Priority: P1)

**Goal**: Expose a shared unread/status bell on the bar and exact-once individual clearing and clear-all in the center.

**Independent Test**: With history available, send three notices, open via the bell, remove an active and an expired entry individually and clear the remaining entries. Verify native dismissal once for active entries, no native closure for archived rows, shared count and default bar insertion without touching explicit lists.

### Tests for User Story 2

- [X] T019 [P] [US2] Update `scripts/tests/bar_defaults_test.go` and `scripts/tests/bar_settings_test.go` for the new default `notifications/bell` contribution, short name, permission, manifest API and preserved explicit bar lists; scan current defaults using API 1.4, and keep separate backward-compatibility coverage for prior manifests. Test disabled/failed contribution and zero versus unavailable status without weakening prior bar behavior.
- [X] T020 [P] [US2] Extend `scripts/tests/notifications_history_test.qml` for clear intent, duplicate close, sender withdrawal racing clear, snapshot-based clear-all preserving subsequent arrivals and active/closed differences. Add corresponding lifecycle and multi-bell/disabled-bar assertions to `scripts/tests/smoke.sh` for SC-002 and FR-006/FR-010.

### Implementation for User Story 2

- [X] T021 [US2] Implement individual removal and snapshot-based clear-all in `modules/notifications/HistoryStore.qml` and `modules/notifications/Main.qml`: set clear intent before calling native `Notification.dismiss()` on active rows, use native close reason as authoritative, remove closed rows locally, and keep later arrivals. Prevent reentrant closure from recreating cleared rows or issuing duplicate dismissals.
- [X] T022 [US2] Wire per-row removal and clear-all actions into `modules/notifications/HistoryRow.qml` and `modules/notifications/NotificationCenter.qml`; disable clear-all on empty history, preserve selected/scroll state on incremental removal, and support pointer and ordinary keyboard controls while center has focus.
- [X] T023 [P] [US2] Create `modules/notifications/BellLook.qml` and `modules/notifications/Bell.qml` as an ordinary bar contribution, inheriting slot font, padding, radius, colors and direction when own overrides are unset, with theme-colored shape/glyph states, exact accessible unread badge, distinct DND and unavailable/unknown states, and no global key capture. Use only its own `api.shared` facade and documented slot facts.
- [X] T024 [US2] Declare `notifications/bell` and `contribute:bar` in `modules/notifications/module.json`, append the bell to the built-in default right list in `modules/bar/module.json`, and implement same-display toggle and another-display auto relocation via validated slot anchor and screen in `modules/notifications/Main.qml`. Ensure named-screen preference has precedence and explicit user bar lists remain untouched.
- [X] T025 [US2] Run updated QML/Go tests in `scripts/tests/notifications_history_test.qml`, `scripts/tests/bar_defaults_test.go`, `scripts/tests/bar_settings_test.go` and private-bus section of `scripts/tests/smoke.sh`. Execute the US2 checks in quickstart steps 1–3, including 20 removal/closure trials, disabled/re-enabled module and independent keyboard access; document SC-002 results in `specs/008-notification-center/research.md`.

**Checkpoint** — The bell and clear controls work independently of DND and advanced placement. No active persistent notification becomes inaccessible due to history eviction.

---

## Phase 5: User Story 3 — Work without interruptions (Priority: P1)

**Goal**: Suppress eligible desktop popups during configurable DND, preserve history and unread state, persist the explicit DND choice, and prevent replay.

**Independent Test**: With center closed and DND on, send 20 ordinary notices and five critical notices, test critical bypass both ways, toggle DND off, and send ten subsequent notices. Verify lifecycle/expiry behavior, no suppressed replay, consistent read counts and saved preference after restart.

### Tests for User Story 3

- [X] T026 [P] [US3] Extend `scripts/tests/notifications_history_test.qml` and `scripts/tests/notifications_settings_test.go` for the policy matrix, sticky suppression, critical urgency changes, waiting versus already-timed notices, default/positive/zero timeouts, DND configuration save/reset and failed writes preserving resolved state.
- [X] T027 [P] [US3] Extend `scripts/tests/smoke.sh` with SC-004 private-bus trials using the actual center toggle, live DND and critical-bypass config, mixed urgency, visible/waiting suppression, native expiry, suppressed replacement and no replay after disabling DND; verify startup preference and all bell instances.

### Implementation for User Story 3

- [X] T028 [US3] Extend the single popup eligibility/reconciliation path in `modules/notifications/Main.qml` and timing state in `modules/notifications/Notice.qml` to enforce the policy matrix before stack selection. On DND activation, bypass changes or urgency replacement, suppress newly ineligible active notices once, preserve started deadlines, start timeout for not-yet-presented timed notices, and clear popup focus before removal from visible stack. Keep suppressed entries permanently outside the popup queue for their logical ID.
- [X] T029 [US3] Add do-not-disturb control to `modules/notifications/NotificationCenter.qml` and preference mutation to its owner in `modules/notifications/Main.qml` using `api.settings.set` / `reset`. Reflect resolved state, disable duplicate writes while pending, report failed writes without content, and keep all `modules/notifications/Bell.qml` instances reactive through the shared facade. No content or read state may enter configuration.
- [X] T030 [US3] Run policy/settings and indicator tests in `scripts/tests/notifications_history_test.qml`, `scripts/tests/notifications_settings_test.go`, `scripts/tests/notifications_indicator_test.qml`, and the DND smoke section in `scripts/tests/smoke.sh`. Execute the US3 persistence check in quickstart step 3 and step 4, including existing Feature VII deadline/critical-displacement regression, and record SC-003 persistence and SC-004 results in `specs/008-notification-center/research.md`.

**Checkpoint** — DND and open-center policies work together, critical bypass is configurable, and closing or disabling either policy never replays suppressed notifications.

---

## Phase 6: User Story 4 — Place and personalize the center (Priority: P2)

**Goal**: Deliver configurable placement and appearance, an optional outside-click backdrop, multi-display relocation, accessible theme roles and deliberate focus restoration.

**Independent Test**: Test eight explicit anchors and auto placement from all four bar edges/styles, user settings changes, contrast, named screen fallback and restoration, outside-click options, Escape and focus restoration.

### Tests for User Story 4

- [X] T031 [P] [US4] Create `scripts/tests/notifications_center_geometry_test.qml` for pure usable-area placement, all eight anchors, automatic placement from four edges using holder rectangles, named, focused, optional primary, available and no-display fallback facts, including missing named target with a different invoking bell, clamping, undersized areas, independent invalid offsets, and anchor preservation under changing geometry.
- [X] T032 [P] [US4] Extend `scripts/tests/smoke.sh` with multi-output placement, live overrides, focus and explicit outside-click consumption/pass-through checks from quickstart steps 5–6; cover all bar styles, rotated display, null/invalid screen, focused/optional-primary/available fallback ordering, missing named target with a different invoking bell, source bell relocation and owner unload. Add required visual measurement steps where automation cannot observe the composed frame.

### Implementation for User Story 4

- [X] T033 [P] [US4] Implement pure placement and fit calculations in `modules/notifications/CenterGeometry.js` for `auto` and eight explicit anchors using actual usable dimensions, normalized invoking anchor geometry, configurable width/height/margin and independently validated offsets. Return resolved rect and content-free per-key warnings for constraints.
- [X] T034 [P] [US4] Implement `modules/notifications/CenterLook.qml` to resolve every panel setting group in `specs/008-notification-center/contracts/settings.md`, including per-role typography, color/opacity, size, row styling and reusable control appearance; validate installed fonts and text contrast against resolved backgrounds, fall back independently by key and report warnings. Reuse existing notification theme math without new dependencies.
- [X] T035 [P] [US4] Implement `modules/notifications/CenterBackdrop.qml` with transparent full-output input capture, no keyboard interactivity, optional/lazy lifetime, and consumed outside-click close request on the center display. Position below the center overlay and verify layering above the bar in live validation; no other output receives the backdrop.
- [X] T036 [US4] Integrate `modules/notifications/NotificationCenter.qml`, `modules/notifications/HistoryRow.qml`, `modules/notifications/CenterGeometry.js`, `modules/notifications/CenterLook.qml` and `modules/notifications/CenterBackdrop.qml` with `modules/notifications/Main.qml`: live screen/slot resolution, named-display restoration, focused/optional-primary/available fallback with compositor verification and explicit screen facts if needed, display disappearance, compositor usable-size settling, scroll-anchor preservation, mask/backdrop option, same-display toggle and cross-display relocation, close/Escape/focus return. Maintain one center and suppress popup focus before deliberate acquisition. If the native screen facts do not satisfy the verified fallback order, extend the existing Go helper boundary with a versioned compositor abstraction and its automated regression checks; document the interface in `specs/008-notification-center/contracts/settings.md` and `docs/notifications.md`.
- [X] T037 [US4] Complete all bell and badge customization/contrast handling in `modules/notifications/BellLook.qml` and `modules/notifications/Bell.qml`, exercising every setting declared in `modules/notifications/module.json`; ensure center and bell use theme roles and named style values, clamp extreme geometry while keeping close and clear controls accessible, and report unavailable fonts or insufficient contrast per key without contents.
- [X] T038 [US4] Run `scripts/tests/notifications_center_geometry_test.qml` and updated `scripts/tests/smoke.sh`. Complete quickstart steps 5–6: 20 timed open/close trials, all anchors/edges/styles, single/dual-output and rotated-display fit, fallback/reconnect and recorded compositor selection for each fallback case, outside click, pointer pass-through, Escape and previous-window focus, plus live contrast measurements for two presets, both wallpaper modes and fallback. Record SC-005 and automated/live appearance parts of SC-006 in `specs/008-notification-center/research.md`.

**Checkpoint** — All four stories deliver their complete behavior and are independently verifiable. The center and bell follow the existing configuration and theme system live.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Complete documentation, privacy, reliability, regression and measurable acceptance gates.

- [X] T039 [P] Update `README.md`, `docs/notifications.md`, `docs/bar.md`, and `docs/module-api.md` with the notification center, default bell and custom list behavior, all settings/defaults, history and DND semantics, service status, explicit `toggle-center` niri binding, popup focus preservation, outside-click option, session-only privacy and 1.4 compatibility.
- [X] T040 [P] Extend the privacy/health acceptance section in `scripts/tests/smoke.sh` and retain existing `scripts/tests/no_network_test.go`, `scripts/tests/no_telemetry_modules_test.go`, `scripts/tests/no_magic_values_test.go` and `scripts/tests/no_hardcoded_colors_test.go` checks; cover exact native status contention/recovery, follower disconnect and stale snapshot, module unload/reload, 256 active limit and closed-limit checks, plus the 20 center and 20 unload/reload cycle idle CPU/PSS procedure and thresholds in quickstart step 7. Inspect isolated directories and diagnostics with 20 identifiable notice fixtures for SC-007. No content, read state or history in logs, CLI/state files or network traffic.
- [X] T041 Run formatting and lint checks plus the complete `make lint`, `make test`, `make build` and applicable `scripts/tests/smoke.sh` sections from `Makefile`; verify all existing bar and Prism behavior, older module API declarations, Feature VII queue/priority/expiry/countdown, override-only config and native service behavior. Resolve regressions without weakening tests. Use direct equivalent Qt 6/Go invocations if the Make wrapper has a documented environment-specific failure, and record the precise result in `specs/008-notification-center/research.md`.
- [X] T042 Execute final [quickstart](quickstart.md) acceptance including five first-use participant trials for SC-006, manual pointer/physical-display and composited-frame timing observations, and SC-007 privacy/health checks. Record actual SC-001–SC-007 counts, timings, capture resolution, closure outcomes, contrast, baseline-relative idle CPU/PSS samples and remaining gaps in `specs/008-notification-center/research.md`. Leave any unperformed or failed acceptance work open.
- [X] T043 Validate implementation and traceability against `specs/008-notification-center/spec.md`, `specs/008-notification-center/plan.md`, `specs/008-notification-center/contracts/`, and root `constitution.md`. Confirm all functional requirements, approved Quickshell-only exception, additive interface, history bounds, scoped ownership, configurable visuals and explicit keyboard behavior satisfy the agreed criteria. Mark completed tasks only after verification.

---

## Dependencies & Execution Order

### Phase Dependencies

```text
Phase 1 Setup (T001–T002)
  -> Phase 2 Foundational (T003–T010)
    -> Phase 3 US1 history/center (T011–T018) [MVP]
      -> Phase 4 US2 bell/clear (T019–T025)
        -> Phase 5 US3 do-not-disturb (T026–T030)
          -> Phase 6 US4 placement/appearance (T031–T038)
            -> Phase 7 Polish and acceptance (T039–T043)
```

### User Story Dependencies

| Story | Required predecessors | Independently demonstrable outcome |
|---|---|---|
| US1 (P1) | Foundation | History and single center via command, bounded records, read/unread, suppression while open. |
| US2 (P1) | US1 history/owner | Bell opens center, clearing exact-once, shared count, preserved custom bar lists. |
| US3 (P1) | US1 owner/lifecycle; US2 bell/clear | DND toggle and critical bypass, silent history, persistent setting and no replay. |
| US4 (P2) | US1 center, US2 bell/slot; US3 integrated policy for final focus checks | Complete customizable placement, theme, display fallback, outside click and focus. |

### Within Each User Story

- Write and observe failing regression tests before the implementation they cover; validate only after relevant changes.
- Complete model/state changes before owner integration and UI wiring. Keep modifications to `Main.qml`, `Notice.qml`, `HistoryStore.qml`, `module.json`, and `smoke.sh` sequential wherever tasks share them.
- Keep the native service as the closure owner. Do not mark a live or manual check complete based solely on code inspection. Run the independent checkpoint at each phase boundary.

### Parallel Opportunities

- Foundation tests T003–T005 can be prepared independently (separate API, settings, and service-state/controller tests). T008 and T009 affect distinct bar-window and notification-manifest files after the contract tests are defined.
- US1 tests T011/T012 can be prepared independently. T014's notice work and T015's row component are independent after the history contract is defined; T016 integrates the row, and T017 needs the store, notice and view complete.
- US2 tests T019/T020 cover separate files. T023's bell rendering is independent of T021/T022's clearing changes once the facade contract exists; T024 integrates the bell afterward.
- US3 tests T026/T027 are separate Go/QML versus smoke files. Owner policy implementation T028 precedes DND state mutation/wiring T029.
- US4 tests T031/T032 are independent. T033–T035 are distinct geometry/look/backdrop files; T036 depends on these and integrates them in shared owner/view files.
- Final docs T039 and health/privacy test work T040 are separate files. T041–T043 run after implementation and tests are complete.

Parallel markers identify independent file work; implementation remains within the project's primary-agent workflow.

## Parallel Examples by User Story

| Story | Independent tasks |
|---|---|
| US1 | T011 history model tests + T012 live test assertions |
| US2 | T019 bar default/compatibility tests + T020 clear/lifecycle tests |
| US3 | T026 policy/settings tests + T027 private-bus DND assertions |
| US4 | T031 geometry tests + T032 live geometry; T033 geometry + T034 appearance + T035 backdrop |

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete setup and foundation (T001–T010).
2. Implement US1 (T011–T018).
3. Validate the center via its command, read history after popup expiry and observe that opening the center suppresses all current/new popups without replay.
4. Demo the MVP after its independent checkpoint passes.

### Incremental Delivery

1. Add US2 bell and clearing, then verify exact-once native outcomes.
2. Add US3 DND and configuration persistence, then verify all suppression and replay cases.
3. Add US4 styling, placement and focus, then verify rendered behavior and display changes.
4. Complete cross-cutting validation and record measurable SC-001–SC-007 outcomes. Full feature readiness requires all required acceptance tasks to pass.

## Notes

- No new notification backend, separate D-Bus observer, runtime dependency, or persistent history is authorized.
- The user-approved QML exception is feature-specific. Preserve the single native sender lifecycle and existing popup settings/semantics.
- All settings, contracts, implementation, docs and tests must agree. User-selected settings override defaults without rewriting unrelated keys.
- No commits without explicit user permission.
