# Implementation Plan: Feature VIII — Notification Center

**Branch**: `main` (active Spec Kit feature `008-notification-center`) | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/008-notification-center/spec.md`

## Summary

Extend the existing notifications module with bounded session history and read state, a single scrollable center, a contributed bar bell and live do-not-disturb policy. Keep Quickshell's native notification service as the single sender-facing endpoint. Separate popup eligibility from native lifecycle so deliberately suppressed notifications remain reviewable and never replay. Use additive module interface 1.4 for module-owned shared state, bar item anchor geometry and safe native-service availability facts. The center is independent of the bar.

## Technical Context

- **Language/Version** — QML/JavaScript, Quickshell 0.3.2 and Qt 6. Existing Go 1.27 helpers continue to resolve module settings and configuration.
- **Primary Dependencies** — Quickshell native Notifications, Qt Quick Controls, Shapes and layer-shell, existing ModuleApi/Modules, Theme and Style, niri. No new runtime dependency.
- **Storage** — One in-memory notification store per loaded module. Up to 256 active notices plus 1–500 closed records (default 100). Only explicit configuration overrides are written to the existing config file.
- **Testing** — Existing Go black-box tests and QML tests, deterministic history/eligibility/placement tests, private-session D-Bus acceptance and live niri geometry, focus and visual checks.
- **Target Platform** — Wayland Linux under niri, single and multiple outputs, four bar edges and existing bar styles.
- **Project Type** — Modular desktop shell.
- **Performance Goals** — SC-001–SC-006 in the spec. Reactive publication on actual state transitions, a virtualized history list, no polling for arrivals or unread count, no retained UI delegates while closed. Keep existing popup timings. Compare idle CPU and proportional set size (PSS) with the baseline using the repeatable 20-cycle procedure and thresholds in quickstart step 7.
- **Constraints** — Session-only notification content, single native service ownership, exact-once native closure, no replay after suppression, no default keyboard binding, no new dependencies. Stay within the existing 128-setting limit and preserve previous settings and module compatibility.
- **Scale/Scope** — At most 756 retained entries, at most one center and one optional outside-click surface, at most one bell per configured bar. Typical closed history 100. No actions, grouping, search or persistence of content.

## Constitution Check

*GATE: Pass with the explicit feature-specific exception below. Re-evaluated after Phase 1.*

| Principle | Design and acceptance |
|---|---|
| I — Thin QML UI / Go | User explicitly authorized bounded history, unread state and suppression policy in QML. Native service remains the lifecycle owner. Existing Go config helpers remain asynchronous. |
| II — Theming | Panel, row, controls, badge and bell colors use theme roles. Validate contrast, live updates, both wallpaper modes, two presets and fallback. |
| III — Modularity | One `notifications` module contributes `notifications/bell` via the public bar slot. Shared state stays on its own API object. Version all additive interface changes and test older callers. |
| IV — Reliability | Keep 256 native-active capacity and separate closed limit, avoid log-content storage, preserve deadlines and closure outcomes, and clean up on unload. Verify contention/recovery using native registration events. |
| V — Configuration | Extend existing validated settings and `api.settings.set` / `reset`. Save explicit do-not-disturb choices only, preserve existing overrides, and report per-key fallback. |
| VI / VII — UX and customizability | Virtualized, readable center with close, clear and interruption controls, theme-driven appearance and eight anchors plus automatic bell placement. Settings matrix is in [settings.md](contracts/settings.md). |
| VIII — Explicit keyboard | Only existing `focus`, new `toggle-center`, and deliberate bell clicks open/focus surfaces. Center closes on Escape or deliberate close, restores previous focus, and consumes outside clicks only with the configured option. Document niri binding; no default binding. |

## Phase 0 — Research

[research.md](research.md) records the verified native API and registration-log behavior, history identity and expiry decisions, module/bar integration, placement, focus and configuration strategy. The private-bus research probe confirmed both native contention and recovery messages are readable through Quickshell's existing logging CLI. Live compositor-specific geometry and input behavior remain implementation acceptance tests, with no unresolved requirement choices.

## Phase 1 — Design

- [Data model](data-model.md) defines active vs closed entries, read state, suppression and exact-once clearing.
- [Notification lifecycle](contracts/lifecycle.md) defines transition and ownership contracts, including replacement and closing semantics.
- [Module and bar interface 1.4](contracts/module-api-1.4.md) specifies shared module state, safe availability reporting, bar slot geometry and command behavior.
- [Settings and UI](contracts/settings.md) defines the manifest additions, defaults, appearance settings, placement and keyboard/pointer behavior.
- [Quickstart](quickstart.md) covers every success criterion and regression tests for Feature VII.

## Project Structure

### Documentation (this feature)

```text
specs/008-notification-center/
├── plan.md
├── spec.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── lifecycle.md
│   ├── module-api-1.4.md
│   └── settings.md
└── tasks.md              # generated by speckit-tasks in the next phase
```

### Source Code (repository root)

```text
modules/
├── notifications/
│   ├── Main.qml               # owner, native service, suppression, center commands
│   ├── Notice.qml             # extend native change/close handling and expiry start
│   ├── NotificationStack.qml # existing popup stack, eligible notices only
│   ├── NotificationPopup.qml  # existing popup and expiry indicator
│   ├── HistoryStore.qml       # bounded ListModel and state transitions
│   ├── NotificationCenter.qml # lazy layer surface and scrollable list
│   ├── HistoryRow.qml         # plain-text entry and remove action
│   ├── CenterBackdrop.qml     # optional full-output outside-click surface
│   ├── CenterGeometry.js      # pure placement and sizing
│   ├── CenterLook.qml         # resolved visual properties and diagnostics
│   ├── Bell.qml               # contributed bar item
│   ├── BellLook.qml           # slot inheritance and badge appearance
│   └── module.json            # settings, toggle-center, contribution, permissions
└── bar/
    ├── BarWindow.qml          # additive slot anchor and background facts
    └── module.json            # default right list adds notifications/bell
singletons/
├── ModuleApi.qml              # module-local shared object and read-only service status
├── Modules.qml                # 1.4, existing log follower status tracking
└── NotificationServiceStatus.js # content-free native registration state decoder
scripts/src/lumen/main.go        # render safe service status in existing modules show
scripts/tests/
├── notifications_history_test.qml
├── notifications_service_status_test.qml
├── notifications_center_geometry_test.qml
├── notifications_settings_test.go
├── module_api_usage_test.go
├── controller_show_test.go
├── bar_defaults_test.go
├── bar_settings_test.go
└── smoke.sh                   # private bus and live integration scenarios
Makefile                         # existing notification test glob
README.md
docs/{notifications,module-api,bar}.md
```

**Structure Decision** — Keep the store and both presentation surfaces in the loaded notifications module. The bar supplies a slot, never owns history or a second center. The core interface additions are generic module-local state and bar geometry, plus a narrow content-free native notification service status field in the existing read-only registry. Existing 1.0–1.3 contributors keep their behavior. The Go source does not need a new service program. If native screen facts and null-screen selection cannot satisfy the verified fallback ordering, extend the existing Go helper boundary with a documented asynchronous compositor abstraction, as specified in the settings contract.

## Post-design gate

The design fulfills the approved Quickshell-only boundary, preserves existing popup semantics outside the new suppression policy, bounds data retention, and uses the ordinary module configuration path. The new interface is additive and documented. Existing bar list overrides are unaffected by the new default. The plan requires tests covering older interface versions, native conflict recovery, keyboard focus, appearance, no content persistence and the full Feature VII lifecycle. All gates pass subject to the approved Principle I exception.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Principle I normally places notification storage and policy in Go. | User approved extending the native Quickshell implementation with bounded session-only history and a small reactive suppression policy. | A separate service would require a copied identity/lifecycle boundary and additional transport or dependency for a small in-memory feature. |
