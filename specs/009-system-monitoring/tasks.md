---
description: "Implementation tasks for Feature IX — System Monitoring Bar Modules"
---

# Tasks: Feature IX — System Monitoring Bar Modules

**Input**: Design documents from `specs/009-system-monitoring/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [monitoring helper](contracts/monitoring-helper.md), [module API 1.5](contracts/module-api-1.5.md), [settings](contracts/settings.md), [quickstart.md](quickstart.md), Constitution 2.1.0.

**Tests** — The specification defines verification for all nine metrics, source failures, configuration, focus, customization and resource targets. The constitution requires Go and QML quality gates and real Quickshell validation. Write story-specific tests before the corresponding implementation, and retain every existing regression assertion.

**Organization** — The shared collection boundary precedes four independently demonstrable user stories. Implementation uses the existing shell, helper and bar entry points.

## Format

- `[P]` identifies work on independent files that can proceed concurrently after its named prerequisites.
- `[US1]` through `[US4]` identify the user story each task delivers.
- All source paths are repository-relative. A task naming several files includes the integration among those files.
- Keep source and comments in English. Use the existing module conventions, public interfaces, configuration layers and test tools.

## Phase 1 — Setup (Shared Infrastructure)

**Purpose** — Establish the current behavior and test environment before introducing monitoring.

- [X] T001 Record the pre-feature baseline in specs/009-system-monitoring/research.md using Makefile targets make build, make lint and make test, existing bar/notification smoke sections in scripts/tests/smoke.sh, and the isolated-session prerequisites in quickstart.md; record current default bar lists, helper/process behavior, available hardware providers and any pre-existing failures without weakening checks.
- [X] T002 Prepare injectable procfs/sysfs fixtures, deterministic clock, mount-stat and bounded command-runner test support in scripts/src/monitoring/fixtures_test.go for collector tests; use temporary test data and ordinary user privileges, with no production fixture-path override exposed to modules.

## Phase 2 — Foundational (Blocking Prerequisites)

**Purpose** — Establish the shared protocol, stable sensor source model, process lifetime, permission-checked API, subscription ownership and reusable passive presentation that every story uses.

### Foundational tests

- [X] T003 [P] Write protocol and dispatch tests in scripts/src/monitoring/main_test.go and scripts/tests/monitoring_helper_test.go for valid discover/sample envelopes, malformed requests, invalid group/source membership, partial results, safe numeric normalization and unavailable reasons; use injected providers and verify the protocol-1 response on stdin/stdout.
- [X] T004 [P] Write shared sensor tests in scripts/src/monitoring/sensors_test.go for stable IDs independent of hwmon numbering, duplicate/ambiguous identity, physical device association, labels, fault/enable state, unavailable/denied readings, valid zero RPM and negative temperature, and parsing only permitted local channels.
- [X] T005 [P] Write subscription and lifetime tests in scripts/tests/monitoring_subscription_test.qml using an injectable helper transport and clock; cover immediate acquisition, one canonical group across multiple consumers, shared memory group, fastest interval, discovery coalescing, pending/available/disabled/unavailable snapshots, changed-source generation, stale deadline, late reply, timeout/reaping, clock correction/suspend, last release and recovery.
- [X] T006 [P] Add API 1.5 permission and compatibility expectations in scripts/tests/module_api_usage_test.go, scripts/tests/modules_manifest_schema_test.go and fixture manifests/entries scripts/tests/fixtures/modules/monitoring-allowed/module.json, scripts/tests/fixtures/modules/monitoring-allowed/Main.qml, scripts/tests/fixtures/modules/monitoring-denied/module.json and scripts/tests/fixtures/modules/monitoring-denied/Main.qml; assert allowed subscription/source discovery, denied access without collection, unload cleanup, old-host rejection and continued API 1.0–1.4 support.
- [X] T007 [P] Write base passive item tests in scripts/tests/monitoring_item_test.qml for unit-bearing plain-text labels, pending/unavailable/disabled distinction, numeric zero, source identity, format conversion and subscription release using a fake public API and bar slot.

### Foundational implementation

- [X] T008 Implement protocol-1 command dispatch, typed source/selection/measurement/group records, validated envelopes, normalized stable IDs, checked values, reason codes, provider registration and dependency-injection seam in scripts/src/monitoring/main.go following contracts/monitoring-helper.md and data-model.md; keep discover/sample usable with independently registered providers so later stories can be introduced incrementally.
- [X] T009 [P] Implement shared hwmon/thermal enumeration, canonical physical-device and channel identity, sensor input/fault validation, and one-channel temperature/RPM observation in scripts/src/monitoring/sensors.go (after T008); keep provider-independent sensor matching reusable by CPU and GPU stories.
- [X] T010 [P] Extend singletons/Backend.qml with an opt-in monitoring request reaping guard and deadline/cancellation handling, retaining timed-out groups until actual process exit and discarding late replies while preserving ordinary existing helper behavior and error semantics; cover failures and recovery from T005.
- [X] T011 [P] Add the fixed monitoring.read permission and version requirement to scripts/src/modules/manifest.go and data/schema/module.schema.json, keeping existing setting types, limits and older permissions compatible; use T006 to verify validation and schema agree.
- [X] T012 Implement private singleton singletons/Monitoring.qml and register it in singletons/qmldir after T008–T010; manage reactive subscriptions, canonical observation keys and independent due groups, shared catalog and fastest required interval, immediate first sample, CPU baseline pass-through, per-subscriber freshness, source-generation rejection, demand-only discovery, no-overlap cancellation/reaping and bounded retry/diagnostic behavior. Keep collection calculations and source identity validation in Go.
- [X] T013 Expose permission-checked api.monitoring.subscribe and api.monitoring.sources plus handle reading/update/release in singletons/ModuleApi.qml; advertise API 1.5 and release owner handles/callbacks on unload via singletons/Modules.qml after T011–T012. Reject malformed arguments without creating demand and keep the existing module API, shared facade and controller protocol compatible.
- [X] T014 Create the initial reusable passive indicator in modules/bar-cpu-load/Item.qml, modules/bar-cpu-load/ItemLook.qml and the valid entry/manifest modules/bar-cpu-load/Main.qml, modules/bar-cpu-load/module.json after T013; implement acquisition/update/destruction independent of visibility, metric identification, default slot/theme-driven appearance, configurable metric label, source label, interval, precision, availability and applicable unit/capacity format behavior from contracts/settings.md. Keep the module absent from default bar lists. The metric-specific appearance override surface is completed in US4.
- [X] T015 Update Makefile to build scripts/bin/monitoring from its production Go files, vet and test its package/collector tests, clean its binary and include monitoring QML tests in make qmltest; retain all previous build/test targets and avoid including test-only code in production binaries.
- [X] T016 [P] Document API 1.5, the permission and handle lifecycle in docs/module-api.md and update current-host version/protocol expectations in scripts/tests/bar_defaults_test.go and scripts/tests/smoke.sh after T013; retain explicit older-version tests and all pre-existing bar/default/module regression behavior.
- [X] T017 Run the foundational tests from scripts/src/monitoring/main_test.go, scripts/src/monitoring/sensors_test.go, scripts/tests/monitoring_helper_test.go, scripts/tests/monitoring_subscription_test.qml, scripts/tests/monitoring_item_test.qml and existing module API checks via Makefile; exercise the allowed/denied fixture modules in an isolated Quickshell session, confirm zero recurring collection when no subscriber exists, and record results in specs/009-system-monitoring/research.md.

**Checkpoint** — One usable shared monitoring boundary, validated helpers, public API and passive indicator pattern. The source-specific stories can now be completed independently.

## Phase 3 — User Story 1: Monitor CPU activity and cooling (P1, MVP)

**Goal** — Three independently selectable CPU indicators show overall utilization, temperature and cooling fan RPM.

**Independent Test** — Add only the CPU load, temperature and fan modules. Observe idle and a controlled workload, compare ten matched readings, select another sensor, and verify one missing sensor leaves other CPU readings usable.

### Tests

- [X] T018 [P] [US1] Write aggregate CPU counter tests in scripts/src/monitoring/cpu_test.go for initial pending, guest exclusion, user/nice/system/irq/softirq/steal accounting, idle+iowait, valid zero/100%, checked counter arithmetic, reset/decrease/hotplug and zero-total intervals.
- [X] T019 [P] [US1] Add CPU-specific sensor ranking and selection tests in scripts/src/monitoring/sensors_test.go for package/coretemp, k10temp Tdie versus Tctl, CPU thermal fallback, multiple CPUs/channels, trusted CPU fan association, explicit shared fan selection and missing explicit selection retention.
- [X] T020 [P] [US1] Add CPU module manifest and config cases to scripts/tests/monitoring_settings_test.go covering API 1.5 permissions, short/full contribution names, defaults, source/interval/precision validation and independent module enable/disable, with default bar lists unaffected.

### Implementation

- [X] T021 [P] [US1] Implement aggregate /proc/stat reading and opaque decimal-string baseline/delta math in scripts/src/monitoring/cpu.go after T018, with one counter read per observation and exact pending/reset semantics from research.md.
- [X] T022 [P] [US1] Implement CPU source ranking, CPU thermal fallback, positively associated fan auto-selection and explicit sensor mapping in scripts/src/monitoring/sensors.go after T019; do not infer CPU cooling from fan channel numbers.
- [X] T023 [US1] Register CPU and sensor observation/discovery routes in scripts/src/monitoring/main.go and complete CPU source-to-group mapping and baseline reset behavior in singletons/Monitoring.qml after T021–T022; isolate unavailable temperature/fan readings and honor explicit source settings.
- [X] T024 [P] [US1] Complete modules/bar-cpu-temperature/module.json, modules/bar-cpu-temperature/Main.qml, modules/bar-cpu-temperature/Item.qml and modules/bar-cpu-temperature/ItemLook.qml after T014; reuse the passive pattern, select a stable CPU temperature sensor and expose Celsius/Fahrenheit and metric-specific settings from contracts/settings.md.
- [X] T025 [P] [US1] Complete modules/bar-cpu-fan/module.json, modules/bar-cpu-fan/Main.qml, modules/bar-cpu-fan/Item.qml and modules/bar-cpu-fan/ItemLook.qml after T014; reuse the passive pattern and display selected fan RPM including zero, with independent interval, identity and unavailable behavior.
- [X] T026 [US1] Document CPU metric meanings, adding the three short or full item IDs, source discovery/selection, defaults, Tctl distinction and absent fan behavior in docs/monitoring.md (create if absent) after T023–T025.
- [X] T027 [US1] Add the CPU live and fixture smoke scenarios to scripts/tests/smoke.sh and run them with the tests in scripts/src/monitoring/cpu_test.go and scripts/tests/monitoring_settings_test.go after T023–T026; compare ten matched intervals per readable CPU metric against quickstart.md SC-001 tolerances, verify failure/recovery SC-002 including sensor selection, and record actual provider and fixture outcomes in specs/009-system-monitoring/research.md.

**Checkpoint** — CPU-only monitoring is a usable MVP, independently demonstrable even without GPU or disk sensor access.

## Phase 4 — User Story 2: Monitor GPU activity and cooling (P1)

**Goal** — Three independent GPU indicators show the selected graphics device's load, temperature and fan speed, including partial hardware support.

**Independent Test** — Add only the GPU items. Compare workload-dependent readings, select another GPU/sensor, and verify partial data, unavailable providers, relative fan labels and disconnect/recovery.

### Tests

- [X] T028 [P] [US2] Write DRM/GPU discovery and selection tests in scripts/src/monitoring/gpu_test.go for canonical PCI/non-PCI identity, card renumbering, AMD busy percent, associated hwmon ranking, multiple GPUs, one common default GPU, merged vendor identity, explicit incompatible/missing sensor and per-metric fallback.
- [X] T029 [P] [US2] Write NVIDIA adapter tests in scripts/src/monitoring/gpu_nvidia_test.go for bounded fixed-argument queries, normalized PCI/UUID matching, CSV/N/A, partial fields, missing utility, permission/driver failures, relative fan target including values above 100 and cancellation/deadline/child reaping.
- [X] T030 [P] [US2] Write Intel adapter tests in scripts/src/monitoring/gpu_intel_test.go for bounded device-specific JSON sampling, complete post-baseline Render/3D class or physical-engine aggregation, invalid/incomplete samples, denied perf access, absent tool, unsupported device, discarded client data and child termination.
- [X] T031 [P] [US2] Extend manifest/config cases in scripts/tests/monitoring_settings_test.go for the three GPU modules, stable device and sensor selectors, per-metric settings, unavailable vs malformed selection and ordinary module registration.

### Implementation

- [X] T032 [P] [US2] Implement GPU discovery, canonical DRM device mapping, deterministic shared default and native AMD busy percentage in scripts/src/monitoring/gpu.go after T028; bind associated hwmon readings via the foundational sensor interface and preserve partial capabilities.
- [X] T033 [P] [US2] Implement optional NVIDIA CLI discovery/query adapter in scripts/src/monitoring/gpu_nvidia.go after T029; normalize identity, request demanded fields together for one device, interpret target fan percentage accurately, return independent field availability, and enforce bounded parsing, shorter child deadline and cancellation/reaping without elevated privileges.
- [X] T034 [P] [US2] Implement optional Intel GPU Tools adapter in scripts/src/monitoring/gpu_intel.go after T030; consume a valid selected-device post-baseline Render/3D sample, discard process/client details, bound output and terminate/reap on completion or deadline. Handle missing/unsupported devices and denied perf access in-band.
- [X] T035 [US2] Combine GPU providers and register discovery/sample groups in scripts/src/monitoring/gpu.go and scripts/src/monitoring/main.go after T032–T034; deduplicate vendor/DRM IDs, prefer associated native temperature/RPM, resolve explicit sensor assignments, preserve one independent group per provider/device and support the helper deadline budget.
- [X] T036 [US2] Integrate GPU catalog resolution and provider-group batching in singletons/Monitoring.qml after T035, keeping all automatic GPU items on the same canonical device, invalidating changed-source observations, and allowing independent sensor/field failure and hotplug recovery.
- [X] T037 [P] [US2] Create modules/bar-gpu-load/module.json, modules/bar-gpu-load/Main.qml, modules/bar-gpu-load/Item.qml and modules/bar-gpu-load/ItemLook.qml after T014; use the shared passive display pattern, device selector and validated percent output.
- [X] T038 [P] [US2] Create modules/bar-gpu-temperature/module.json, modules/bar-gpu-temperature/Main.qml, modules/bar-gpu-temperature/Item.qml and modules/bar-gpu-temperature/ItemLook.qml after T014; expose independent GPU/device/sensor selection and Celsius/Fahrenheit.
- [X] T039 [P] [US2] Create modules/bar-gpu-fan/module.json, modules/bar-gpu-fan/Main.qml, modules/bar-gpu-fan/Item.qml and modules/bar-gpu-fan/ItemLook.qml after T014; show RPM where measured, clearly label provider relative/target fan percentage otherwise, and distinguish zero from unavailable.
- [X] T040 [US2] Document GPU metric/provider meanings, stable IDs, examples for selecting integrated/discrete devices and fans, partial support and optional tool behavior in docs/monitoring.md (create if absent) after T035–T039; list NVIDIA and Intel utilities as optional in docs/dependencies.md and README.md.
- [X] T041 [US2] Add GPU fixture and real-bar smoke scenarios to scripts/tests/smoke.sh after T036–T040; run GPU collector tests in scripts/src/monitoring/gpu_test.go, scripts/src/monitoring/gpu_nvidia_test.go and scripts/src/monitoring/gpu_intel_test.go, and compare ten matched samples on available GPU hardware using SC-001 tolerances and SC-002 recovery trials. Record each verified and unavailable hardware/vendor trial separately in specs/009-system-monitoring/research.md.

**Checkpoint** — GPU monitoring is usable by itself. AMD, NVIDIA and Intel adapter behavior is covered by deterministic fixtures; actual provider hardware trials are recorded separately.

## Phase 5 — User Story 3: See available memory and storage (P1)

**Goal** — Separate RAM, swap and disk indicators show available capacity with selectable formats and local filesystem selection.

**Independent Test** — Add only RAM, swap and disk. Compare MemAvailable/SwapFree and filesystem available bytes, change memory and test-file allocation, select a mounted filesystem and exercise its removal/restoration.

### Tests

- [X] T042 [P] [US3] Write memory collector tests in scripts/src/monitoring/memory_test.go for MemAvailable/MemTotal and SwapFree/SwapTotal, binary kB conversion/overflow, partially missing fields, compressed swap aggregation, no swap, full swap, unknown totals and malformed values.
- [X] T043 [P] [US3] Write disk collector tests in scripts/src/monitoring/disk_test.go for mountinfo escaping and stacked mounts, local versus network-capable types, Fstatfs Bavail/Blocks/Frsize, reserved capacity, arithmetic overflow, zero/full disk, unknown total, permission error and mount identity race before/after observation.
- [X] T044 [P] [US3] Add RAM, swap and disk manifest/config tests in scripts/tests/monitoring_settings_test.go for independent module names, capacity formats, precision, disabled swap label, default root mount, malformed mount fallback and valid missing mount retention.

### Implementation

- [X] T045 [P] [US3] Implement aggregate proc/meminfo observation in scripts/src/monitoring/memory.go after T042, deriving independent RAM and swap states from one read with checked byte conversion and distinct disabled/zero/unknown-total semantics.
- [X] T046 [P] [US3] Implement local mount catalog, exact mount selection and descriptor-based validated Fstatfs collection in scripts/src/monitoring/disk.go after T043; reject remote/unknown network-capable filesystem types before accessing them, recheck mount identity after observation, and preserve absent-mount semantics.
- [X] T047 [US3] Register memory and mount discovery/sample groups in scripts/src/monitoring/main.go and wire memory coalescing, mount source refresh and independent per-mount deadlines in singletons/Monitoring.qml after T045–T046; retain selected mount on absence and use per-key default only for malformed selection.
- [X] T048 [P] [US3] Create modules/bar-ram/module.json, modules/bar-ram/Main.qml, modules/bar-ram/Item.qml and modules/bar-ram/ItemLook.qml after T014, with available byte, available percentage and available/total formatting from the shared pattern.
- [X] T049 [P] [US3] Create modules/bar-swap/module.json, modules/bar-swap/Main.qml, modules/bar-swap/Item.qml and modules/bar-swap/ItemLook.qml after T014, with distinct disabled state and valid zero unused capacity.
- [X] T050 [P] [US3] Create modules/bar-disk/module.json, modules/bar-disk/Main.qml, modules/bar-disk/Item.qml and modules/bar-disk/ItemLook.qml after T014, with default root and selectable exact local mount, optional source identity and available capacity formats.
- [X] T051 [US3] Document available capacity semantics, binary units, disabled swap, selected mount and discovery examples in docs/monitoring.md (create if absent) after T047–T050.
- [ ] T052 [US3] Add memory/storage smoke scenarios to scripts/tests/smoke.sh after T047–T051, run scripts/src/monitoring/memory_test.go and scripts/src/monitoring/disk_test.go, compare ten matched readings using SC-001 tolerances, verify failure/restoration including removable local mount, and record real/fixture outcomes in specs/009-system-monitoring/research.md. Use bounded allocations and dedicated writable test volumes.

**Checkpoint** — All three P1 stories are independently usable. All nine indicators can coexist through the ordinary bar lists.

## Phase 6 — User Story 4: Personalize monitoring and keep the bar responsive (P2)

**Goal** — All nine items provide the complete customization surface, preserve application focus, follow live configuration and share demand across output instances and authorized consumers.

**Independent Test** — Configure indicators on two displays, exercise each appearance category, four edges and three styles, change intervals, inject a failed reading, and remove all items. Verify no duplicate sampling, focus movement or retained demand.

### Tests

- [X] T053 [P] [US4] Extend scripts/tests/monitoring_settings_test.go with every appearance key/default/range in contracts/settings.md for all nine manifests, parity of shared presentation sources, per-key fallback/reset, override-only persistence, source selection restart, unknown-key retention, and unchanged existing bar lists.
- [X] T054 [P] [US4] Extend scripts/tests/monitoring_item_test.qml with every appearance category, unit/format and source labels, installed/unavailable fonts, readable contrast and opacity fallback, horizontal/vertical sizing, long label, optional icon, zero/pending/unavailable/disabled layout, and absent implicit focus/popup behavior.
- [X] T055 [P] [US4] Extend scripts/tests/monitoring_subscription_test.qml with multi-output and authorized third-party shared subscriptions, rapid reconfiguration during outstanding requests, staging/dropped/hidden-unavailable contribution lifetime, faster/slower interval change, disable/reload, output loss, final release and rate-limited diagnostic assertions.

### Implementation

- [X] T056 [US4] Complete shared customizable appearance in modules/bar-cpu-load/ItemLook.qml and modules/bar-cpu-load/Item.qml after T053–T054, using role/contrast fallback with effective slot background, font validation, label/unit/icon presentation, item dimensions, shape, opacity, spacing, border, alignment, accessible text, and four-edge adaptation; keep named warnings and per-key fallback, all values driven by declared settings or tokens.
- [X] T057 [P] [US4] Add the full shared appearance manifest rules and synchronize common indicator/ItemLook behavior from T056 into modules/bar-cpu-load/module.json, modules/bar-cpu-temperature/module.json, modules/bar-cpu-temperature/Item.qml, modules/bar-cpu-temperature/ItemLook.qml, modules/bar-cpu-fan/module.json, modules/bar-cpu-fan/Item.qml and modules/bar-cpu-fan/ItemLook.qml.
- [X] T058 [P] [US4] Add the same appearance rules and synchronize presentation from T056 into modules/bar-gpu-load/module.json, modules/bar-gpu-load/Item.qml, modules/bar-gpu-load/ItemLook.qml, modules/bar-gpu-temperature/module.json, modules/bar-gpu-temperature/Item.qml, modules/bar-gpu-temperature/ItemLook.qml, modules/bar-gpu-fan/module.json, modules/bar-gpu-fan/Item.qml and modules/bar-gpu-fan/ItemLook.qml.
- [X] T059 [P] [US4] Add the same appearance rules and synchronize presentation from T056 into modules/bar-ram/module.json, modules/bar-ram/Item.qml, modules/bar-ram/ItemLook.qml, modules/bar-swap/module.json, modules/bar-swap/Item.qml, modules/bar-swap/ItemLook.qml, modules/bar-disk/module.json, modules/bar-disk/Item.qml and modules/bar-disk/ItemLook.qml.
- [X] T060 [US4] Integrate the complete nine-module live test configuration and instrumented demand/collection counts into scripts/tests/smoke.sh and the permitted fixture in scripts/tests/fixtures/modules/monitoring-allowed/Main.qml after T055–T059; exercise source change, module/list toggling, screen loss, staging recovery, fastest interval, last release and scoped errors through real module/bar entry points. Keep test counters in the test harness and avoid adding production telemetry or inspection endpoints.
- [X] T061 [US4] Reconcile current-host 1.5 schema/API/bar expectations and retain earlier compatibility in scripts/tests/module_api_usage_test.go, scripts/tests/bar_defaults_test.go, scripts/tests/bar_settings_test.go and scripts/tests/monitoring_settings_test.go; enforce common-source parity and preserve all previous configuration, module, focus and bar regression checks.
- [X] T062 [US4] Document all nine item IDs, appearance and metric settings, live selection/placement, source discovery, per-key fallback, passive keyboard behavior and existing niri bar-focus binding in docs/monitoring.md and docs/bar.md; include example layouts and distinguish unavailable data, pending and disabled swap.
- [X] T063 [US4] Run all nine-module integration checks from scripts/tests/smoke.sh and scripts/tests/monitoring_subscription_test.qml, scripts/tests/monitoring_item_test.qml and scripts/tests/monitoring_settings_test.go after T060–T062; verify multi-output and third-party coalescing, interval changes, source recovery, live settings and removal using quickstart.md. Record SC-002 and SC-007 outcomes in specs/009-system-monitoring/research.md.

**Checkpoint** — All monitoring items are usable together and independently, fully customizable and owned by a shared demand-driven service.

## Phase 7 — Polish & Cross-Cutting Concerns

**Purpose** — Complete the specified acceptance matrix and repository quality gates.

- [X] T064 [P] Review and finish user/developer documentation in README.md, docs/dependencies.md, docs/module-api.md, docs/bar.md and docs/monitoring.md against all three contracts, including optional provider limitations, no default keyboard binding, source discovery and manual validation commands.
- [ ] T065 Run the complete Go and QML quality gates via Makefile (gofmt check, go vet, go test including collector tests, qmlformat, qmllint, qmltest, make build and make lint), all existing and added module/bar/Prism/notification regressions in scripts/tests/smoke.sh, and document results and resolved regressions in specs/009-system-monitoring/research.md.
- [ ] T066 Execute and record SC-001/SC-002 actual hardware matrix using specs/009-system-monitoring/quickstart.md with ten matched accuracy intervals and ten representative failure/restoration trials per provider; distinguish NVIDIA, Intel, AMD and other accessible device/sensor readings from fixture-only coverage, and record any genuinely unavailable hardware tests in specs/009-system-monitoring/research.md for follow-up.
- [ ] T067 Execute SC-004 visual matrix from specs/009-system-monitoring/quickstart.md across all nine items, all four edges, three styles, two scales, two presets, light/dark wallpaper palettes and fallback; measure live setting changes within one second and normal text contrast ≥4.5:1, verify all customization categories and default thickness fit, and record results in specs/009-system-monitoring/research.md.
- [X] T068 Execute SC-005 resource trial using specs/009-system-monitoring/quickstart.md and the monitoring section in scripts/tests/smoke.sh; measure five-minute idle baseline and all-nine-item run, count helper and exited child CPU as well as shell CPU, verify additional average below 2% of one logical CPU and duplicate-output collection counts unchanged, and record values and last-demand stop timing in specs/009-system-monitoring/research.md.
- [X] T069 Execute SC-006 100-cycle settled PSS and 20 focus trials plus SC-007 restart/reset/privacy checks using specs/009-system-monitoring/quickstart.md and scripts/tests/smoke.sh; verify 12% PSS bound, no abandoned collection or duplicate delegates, unchanged application focus, existing bar interaction, per-key overrides and no measurement persistence/network, recording outcomes in specs/009-system-monitoring/research.md.
- [ ] T070 Conduct SC-003 first-use validation with five first-time user trials using docs/monitoring.md and specs/009-system-monitoring/quickstart.md; record actual task completion, understanding and timing in specs/009-system-monitoring/research.md (at least four within five minutes). If participants are unavailable, retain the unverified trial as pending.
- [X] T071 Review every SC and FR against specs/009-system-monitoring/spec.md, the recorded results in specs/009-system-monitoring/research.md and applicable source/tests; recheck all eight constitutional principles, version compatibility and the quickstart commands, recording any pending hardware or human-only acceptance gates accurately before declaring feature acceptance.

## Dependencies & Execution Order

### Phase Dependencies

- Setup (Phase 1) establishes the baseline and fixtures.
- Foundation (Phase 2) depends on setup and blocks each story. The generic sensor collector and passive UI pattern are shared prerequisites.
- US1, US2 and US3 (Phases 3–5) each depend on Foundation. None requires another story's metric implementation to demonstrate its own scope.
- US4 (Phase 6) depends on Foundation and the nine item contributions delivered by US1–US3 for the full customization and multi-output acceptance matrix.
- Polish (Phase 7) depends on all implemented stories and closes the specification's acceptance matrix. Actual hardware and human-only trials are recorded according to the available evidence.

```mermaid
flowchart TD
    Setup["Phase 1: Setup"] --> Foundation["Phase 2: Foundation"]
    Foundation --> CPU["US1 P1: CPU"]
    Foundation --> GPU["US2 P1: GPU"]
    Foundation --> Capacity["US3 P1: Memory and disk"]
    CPU --> Personalization["US4 P2: Personalization"]
    GPU --> Personalization
    Capacity --> Personalization
    Personalization --> Acceptance["Phase 7: Acceptance"]
```

### Within Each User Story

- Write and run the new story tests before changing the corresponding implementation. A new behavior test should fail before the behavior exists; previously implemented regression behavior must continue to pass.
- Collector implementations and independent module packages can proceed after their respective test and foundation prerequisites.
- Shared dispatcher, broker, manifest test file, smoke script and documentation edits must be integrated sequentially when they overlap. The story gates run after all its providers and packages are connected.
- Tests use deterministic fixtures for absent hardware and real system readings when exposed. Absent hardware is a supported state; fixture coverage cannot establish performance or accuracy on hardware that was unavailable.
- Checkpoints support independent demonstration. Complete all stories and required acceptance gates before marking the full feature complete.

### Parallel Opportunities

The following groups contain disjoint work after their listed prerequisites.

| Phase | Independent groups |
|---|---|
| Foundation | T003–T007 test files after T002; T009–T011 shared sensor, Backend and manifest work after T008 and their corresponding tests |
| US1 | T018–T020 tests; T021 and T022 collectors after their tests; T024 and T025 module packages after the base indicator |
| US2 | T028–T031 tests; T032–T034 providers after their tests and foundation interfaces; T037–T039 module packages |
| US3 | T042–T044 tests; T045 and T046 collectors after their tests; T048–T050 module packages |
| US4 | T053–T055 tests; T057–T059 disjoint package synchronization after T056 |

Shared files across stories are explicitly serialized by their integration tasks. Parallel opportunities describe independent code work and do not require delegation.

## Parallel Execution Examples

### US1

After the Foundation checkpoint, T018, T019 and T020 can be prepared independently. T021 and T022 implement the CPU counters and sensor ranking in separate Go files. T024 and T025 add the temperature/fan modules without editing the shared broker. Complete T023, T026 and T027 in dependency order after their prerequisites.

### US2

T028, T029, T030 and T031 cover disjoint test files. T032, T033 and T034 implement distinct GPU provider files using the agreed base interfaces. T037, T038 and T039 implement the separate GPU module packages, then T035–T036 connect the providers and T040–T041 complete documentation and acceptance.

### US3

T042, T043 and T044 are independent tests. T045 and T046 implement memory and disk collectors independently. T048, T049 and T050 add separate metric modules. T047 integrates the collectors through the shared dispatcher and broker, then T051–T052 document and validate.

### US4

T053, T054 and T055 cover settings, presentation, and subscription tests in separate files. Finish the common presentation in T056. T057, T058 and T059 can then synchronize distinct module files. Complete T060–T063 after all copies and contracts agree.

## Implementation Strategy

### MVP First (US1)

1. Complete setup and Foundation.
2. Implement all three CPU indicators and run the CPU story checkpoint independently.
3. Demonstrate load, temperature, fan, explicit source selection and isolated unavailability through the existing bar.

### Incremental Delivery

1. Add GPU monitoring after the Foundation is ready. Exercise each driver adapter and shared automatic selection.
2. Add RAM, swap and disk monitoring using the same API. Demonstrate memory/storage capacity without CPU/GPU items.
3. Complete the appearance/placement and shared-demand matrix for all nine indicators.
4. Execute the full quality, resource, focus, availability, configuration and first-use acceptance matrix. Keep outstanding actual hardware or human trials visible.

## Coverage Map

| Requirement | Implementing tasks | Acceptance tasks |
|---|---|---|
| FR-001 independent modules, placement/defaults | T014, T024–T025, T037–T039, T048–T050 | T027, T041, T052, T063, T065 |
| FR-002 CPU load | T021, T023 | T027, T066 |
| FR-003 CPU temperature and fans | T009, T022–T025 | T027, T066 |
| FR-004–FR-005 GPU metrics, device/sensor selection | T032–T039 | T041, T066 |
| FR-006 RAM/swap | T045, T047–T049 | T052, T066 |
| FR-007 disk | T046–T047, T050 | T052, T066 |
| FR-008 metric/unit formatting | T014, T024–T025, T037–T039, T048–T050, T056–T059 | T027, T041, T052, T067 |
| FR-009–FR-011 cadence, failure, shared read-only service | T008–T013, T023, T035–T036, T047, T060 | T017, T063, T066, T068–T069 |
| FR-012 configuration | T014, T023–T025, T036–T039, T047–T050, T056–T059 | T063, T069 |
| FR-013 appearance | T056–T059 | T063, T067 |
| FR-014 keyboard/focus | T014, T056, T062 | T063, T069 |
| FR-015 documentation | T016, T026, T040, T051, T062, T064 | T070, T071 |

| Success criterion | Acceptance |
|---|---|
| SC-001 accuracy | T027, T041, T052, T066 |
| SC-002 availability and recovery | T027, T041, T052, T063, T066 |
| SC-003 first use | T070 |
| SC-004 visual customization | T067 |
| SC-005 collection CPU/sharing | T068 |
| SC-006 lifetime and focus | T069 |
| SC-007 override and restart | T063, T069 |

## Notes

- Implementation and available automated/live acceptance checks are complete. Five validation tasks remain open: physical removable-mount restoration (T052), the baseline-reproduced Prism regression (T065), unavailable real GPU hardware and remaining provider recovery trials (T066), second-scale physical validation (T067), and independent first-time-user trials (T070). See [research.md](research.md) for measurements and verification details.

- Use the existing Makefile, test fixtures and module contracts. Do not remove or weaken regressions to accommodate the additive version or new modules.
- Complete story tests and checkpoints before moving to the next independent increment. Record measured results and evidence in research.md.
- No changes are committed without explicit user permission.
- Source and appearance fallback must distinguish malformed settings from valid selections that temporarily lack a reading.
