# Implementation Plan: Feature IX — System Monitoring Bar Modules

**Branch**: `main` (active Spec Kit feature `009-system-monitoring`) | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/009-system-monitoring/spec.md`

## Summary

Ship nine independent, passive bar modules for CPU load, CPU temperature, CPU fan speed, GPU load, GPU temperature, GPU fan speed, available RAM, available swap and available disk capacity. Each uses the existing bar contribution and configuration conventions. A shared, demand-driven monitoring service exposes reactive subscriptions through an additive module interface 1.5. Short-lived Go helpers collect and interpret local Linux readings asynchronously through the existing Backend boundary. Module instances consume the same canonical measurements across screens. No monitoring helper runs without demand, and the default bar lists stay as currently shipped.

## Technical Context

- **Language/Version** — Go 1.27+ standard library, QML/JavaScript with Qt 6 and Quickshell 0.3+ (current project stack).
- **Primary Dependencies** — Existing Backend, ModuleApi, Modules, Config, Theme, Style and bar slots. Linux procfs, hwmon, DRM sysfs and filesystem statistics. Optional driver-provided `nvidia-smi` and `intel_gpu_top` (Intel GPU Tools) only for their applicable hardware. No additional mandatory runtime or Go module dependencies.
- **Storage** — One in-memory collection registry, source catalog and latest result per demanded canonical source, plus one prior CPU counter sample. Existing configuration file stores only explicit settings. No measurement history, new state file or telemetry.
- **Testing** — Go collector unit tests with an injectable filesystem/command runner, existing black-box helper and manifest/schema tests, Qt 6 QML subscription and presentation tests, isolated real Quickshell/niri smoke and resource trials.
- **Target Platform** — Local Linux Wayland sessions already supported by Lumen (current runtime is niri). No new compositor-specific monitoring code.
- **Project Type** — Modular desktop shell and local helper programs.
- **Performance Goals** — Default 2-second collection, configurable 1–60 seconds. Initial and recovered valid readings within two configured intervals. Additional CPU below 2% of one logical CPU over five idle minutes, including helper and optional child work. No duplicated source collection when displaying identical items on another screen. Memory remains within the SC-006 tolerance after 100 changes.
- **Constraints** — Ordinary user permissions, asynchronous collection, read-only local sources, no remote filesystem probing, no global bindings or popup surfaces. One-shot helper model and existing config limits remain in place. Optional providers must fail independently and terminate their child processes.
- **Scale/Scope** — Nine separately enabled modules, each with a single contribution. Measurements and subscriptions are bounded by active demand and released on unload. Each metric has its own source, interval and appearance settings. Hardware may expose a subset of metrics.

## Constitution Check

*GATE: Pass. Re-evaluated after Phase 1.*

| Principle | Design and acceptance |
|---|---|
| I — Thin QML UI / Go | Go owns discovery, reading, parsing, source identity, validation, counter arithmetic and unit conversion inputs. A small QML broker maintains subscription lifetimes and asynchronous helper deadlines. No UI-thread I/O, blocking subprocesses or per-item polling logic. |
| II — Theming | Every indicator uses semantic theme roles and effective bar background. Use the existing contrast fallback approach, verify two presets, both wallpaper modes and fallback, and check live updates. |
| III — Modularity | Nine bundled modules use ordinary manifests, slots and the public permission-checked monitoring subscription interface. A single shared broker owns measurement collection; no module reads another module's internals. Interface 1.5 is additive. |
| IV — Reliability | Demand-based grouping, bounded one-shot requests, independent provider failure, stale-result rejection, cancellation and automatic recovery. Test hung/missing sources, hotplug and repeated changes, including multi-output demand. |
| V — Configuration | Per-module settings use current manifest scalar types and existing validation, merge, override-only persistence and live reload. Source semantic validation is additional to schema validation, with per-key fallback and diagnostics. |
| VI / VII — UX and customizability | Shared visual pattern following existing bar facts. Each module declares its own appearance, formatting, source and interval settings. All four edges, three styles and display scales are exercised. |
| VIII — Explicit keyboard | Indicators have no keyboard commands, implicit focus or popups. Existing bar focus command stays available with a documented niri example. Verify application focus and unaffected interactive items. |

## Phase 0 — Research

[Research](research.md) records the existing module/backend constraints, verified Linux data sources and optional GPU provider choices, stable identity, collection and lifetime decisions. Local procfs, AMD DRM/hwmon and CPU temperature readings were inspected. NVIDIA utility is installed locally, but its driver is unavailable; Intel utility is absent. Vendor-specific hardware coverage remains part of implementation acceptance.

## Phase 1 — Design

- [Data model](data-model.md) defines source identity, requests, subscriptions, measurements and lifecycle transitions.
- [Monitoring helper protocol](contracts/monitoring-helper.md) defines the one-shot JSON transport, Linux providers, discovery and sample semantics.
- [Module interface 1.5](contracts/module-api-1.5.md) defines authorization, reactive subscriptions, batching, cancellation and compatibility.
- [Settings and bar items](contracts/settings.md) defines nine module IDs, manifest choices, presentation and customization.
- [Quickstart](quickstart.md) defines runnable validation and the hardware/fixture acceptance matrix for SC-001–SC-007.

## Project Structure

### Documentation (this feature)

```text
specs/009-system-monitoring/
├── plan.md
├── spec.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monitoring-helper.md
│   ├── module-api-1.5.md
│   └── settings.md
└── tasks.md                      # generated by speckit-tasks
```

### Source Code (repository root)

```text
scripts/src/monitoring/
├── main.go                       # protocol-1 dispatch and envelopes
├── cpu.go                        # aggregate counters and interval calculation
├── memory.go                     # MemAvailable and SwapFree
├── disk.go                       # mount identity and capacity
├── sensors.go                    # hwmon/thermal identity and source selection
├── gpu.go                        # GPU discovery and common mapping
├── gpu_nvidia.go                 # optional bounded NVIDIA query
├── gpu_intel.go                  # optional bounded Intel GPU Tools sample
└── *_test.go                     # collector fixtures and injected failures
singletons/
├── Monitoring.qml                # subscription registry and asynchronous dispatch
├── ModuleApi.qml                 # permission-checked monitoring facade
├── Modules.qml                   # advertise 1.5, release owned subscriptions
├── Backend.qml                   # retain existing transport, scoped cancellation/reaping
└── qmldir                        # private service registration
modules/
├── bar-cpu-load/
├── bar-cpu-temperature/
├── bar-cpu-fan/
├── bar-gpu-load/
├── bar-gpu-temperature/
├── bar-gpu-fan/
├── bar-ram/
├── bar-swap/
└── bar-disk/                     # each: module.json, Main.qml, Item.qml, ItemLook.qml
data/schema/module.schema.json    # additive monitoring.read permission
scripts/src/modules/manifest.go   # corresponding permission/API validation
scripts/tests/
├── monitoring_helper_test.go     # black-box protocol/fixtures
├── monitoring_settings_test.go   # manifests, defaults, per-key validation
├── monitoring_subscription_test.qml
├── monitoring_item_test.qml
├── module_api_usage_test.go      # include 1.5 contract, retain earlier checks
└── smoke.sh                      # real monitoring bar section and resource checks
Makefile                          # build monitoring helper, run collector and QML tests
README.md
docs/{module-api,bar,dependencies,monitoring}.md
```

**Structure Decision** — Keep the existing shell plus time-limited helper architecture. Add one core read-only monitoring service because separate modules and future consumers need the same data owner. Existing modules receive only the documented API. Nine self-contained manifests keep every item independently configurable and avoid enlarging the manifest's 128-setting limit. Reuse the current built-in ItemLook pattern and maintain identical common display source across the monitoring modules with a parity check, following the existing clock/sound/battery practice. Keep the existing bar host and layout protocol.

## Post-design gate

The design uses the existing asynchronous helper process model and keeps discovery/calculation in Go. The only module interface change is additive and versioned, with matching manifest validator/schema updates and compatibility checks. All nine modules have passive keyboard behavior and use the established live override mechanism. Optional GPU adapters are justified by driver-specific readings that may lack a common kernel interface. Control Center remains a later, final feature under Constitution 2.1.0. All constitution gates pass; no exception is requested.
