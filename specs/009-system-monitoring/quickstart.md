# Quickstart: Validate System Monitoring Bar Modules

## Prerequisites and setup

Run after implementation on a test niri/Wayland desktop with Go 1.27+, Quickshell 0.3+, Qt 6 tools and an ordinary user account. Use available real CPU, GPU, sensor and storage sources. Optional NVIDIA driver utility and Intel GPU Tools are only necessary to exercise their corresponding hardware. Use fixture tests for missing hardware, failure injection, and deterministic workload readings. Keep the existing session configuration isolated.

```sh
make build
make lint
make test
python3 scripts/tests/monitoring_accuracy.py
scripts/tests/smoke.sh --section 21
scripts/tests/smoke.sh --section 21v
scripts/tests/smoke.sh --section 21r
printf '%s\n' '{"protocol":1}' | scripts/bin/monitoring discover
printf '%s\n' '{"protocol":1,"group":"memory","requests":[{"metric":"ram","sourceId":"system:ram"},{"metric":"swap","sourceId":"system:swap"}]}' | scripts/bin/monitoring sample
```

Verify the discovery catalog and memory sample agree with [helper protocol](contracts/monitoring-helper.md). Run Go collector tests through make test (add the new package tests to the target) and the existing module/bar/notification regression suites. Check module interface 1.5 and compatibility of 1.0–1.4, API permission denial, unchanged default lists and override-only resolution. New QML tests should be included in make qmltest.

For real shell acceptance, use a test compositor session or isolated private session bus from that session:

```sh
dbus-run-session -- bash
monitor_test_dir=$(mktemp -d)
export LUMEN_CONFIG_FILE="$monitor_test_dir/config.json"
export LUMEN_USER_MODULES_DIR="$monitor_test_dir/modules"
export XDG_CONFIG_HOME="$monitor_test_dir/config"
export XDG_STATE_HOME="$monitor_test_dir/state"
export XDG_CACHE_HOME="$monitor_test_dir/cache"
printf '%s\n' '{"log":{"level":"debug"},"modules":{"test-surface":{"enabled":false}}}' > "$LUMEN_CONFIG_FILE"
qs -p "$PWD" --no-color &
monitor_test_pid=$!
```

Use the test instance's configuration and target IPC with `qs ipc --pid "$monitor_test_pid" call lumen modulesList` or `moduleShow bar-cpu-load`. In an isolated desktop with a single Lumen instance, the equivalent is `scripts/bin/lumen modules show bar-cpu-load`. Initially confirm the existing default bar lists and zero monitoring collection. Edit the temporary config to include all nine IDs in the [settings contract](contracts/settings.md), distributed across left/center/right. Ensure enough screen space or exercise smaller subsets individually. Verify each module appears in the registry and is independently removable/disableable.

## 1. Measurement accuracy (SC-001, US1–US3)

Use ten matched observation intervals for each available metric on appropriate hardware, recording values and timestamps with the precision settings adequate to compare.

- CPU: compare with aggregate counters from /proc/stat over the same interval using the documented busy-time convention. Observe idle and a short controlled workload, terminate the workload after measurement. Check first sample pending and reset behavior in fixtures.
- CPU/GPU temperature and fan: compare with the actual selected hwmon input and labels, or an available independent sensor tool. Test Celsius/Fahrenheit, zero RPM, negative temperature fixture and explicit selection of another channel. Verify unassociated fans are selectable and never automatically labeled CPU fans based solely on channel number.
- GPU: compare AMD gpu_busy_percent, NVIDIA query-gpu and the Intel Render/3D provider sample as relevant. On a two-GPU fixture and a real multi-GPU machine when available, verify stable identity, common automatic GPU, independent explicit selections and sensor association. Test GPU load/temperature with unsupported fan, both RPM and relative fan percentage including provider-specific meaning.
- RAM/swap: compare /proc/meminfo MemAvailable, MemTotal, SwapFree, SwapTotal. Allocate and release a bounded amount of memory in a controlled test, confirm capacity updates. Use fixtures for no swap, compressed swap, fully occupied swap and unknown total. Do not force swap exhaustion on a working desktop.
- Disk: compare `df -B1 --output=avail,size /` and the selected local mount. Write and remove a small file only in a dedicated writable test directory on that filesystem; confirm changed available amount. Include fixture coverage of reserved blocks, full capacity, unknown total, escaped mount names, remote exclusions and disappearing mount.

Apply tolerances from SC-001: five percentage points for load, 1 °C for temperature, 50 RPM or one percentage point for relative fan, 2% of total or rounding increment for capacity. Record hardware, driver/provider and source ID. If vendor hardware is unavailable, record fixture coverage separately and leave that real-hardware trial unverified.

## 2. Availability and recovery (SC-002)

At the default two-second interval, observe initial valid readings within four seconds. Use injected provider fixtures to repeat ten failure/restoration trials per provider and exercise permission denied, malformed output, missing tool, hung helper, stale responses, no swap, full swap/disk, real zero utilization and fan, GPU disconnect and sensor renumbering. Verify only affected results show N/A by their deadline, with no stale value displayed, and restore fresh within four seconds once readable. On a dedicated removable local volume, select its mount, unmount and remount it at the same location; verify the parent filesystem is never substituted. Verify relative fan fallback and explicit source identity retention, hide-unavailable recovery even in islands staging, and no repeated absence logs.

## 3. First use (SC-003)

Ask five first-time users to use only the monitoring and bar documentation to add CPU load, available RAM and a selected disk, then explain each value and unit. At least four must complete within five minutes. Confirm discovery examples give usable selection strings without editing module source.

## 4. Appearance and keyboard (SC-004, SC-006)

Exercise every settings category for every item, including label/source, number formats, units, optional icon, fonts, roles, opacity, dimensions, margin/padding/gap, radius, borders and alignment. Test all four edges and all three existing styles at two display scales, two presets, light/dark wallpaper palettes and fallback. Verify within one second, 4.5:1 normal text contrast and default item fit across thickness. Test long labels, invalid font and low-contrast roles with per-key diagnostics. Overflow uses the established bar order and restored items return correctly.

With an ordinary application focused, perform 20 load, hover, sample, source/appearance change, and removal trials. Focus must stay with the application. No indicator is interactive or opens a popup. Invoke the existing explicit bar focus command via the documented niri binding and verify clock/sound/notification interactions and Escape behavior remain correct.

## 5. Collection and resource efficiency (SC-005, SC-006)

In an isolated session on representative hardware, establish a five-minute idle baseline with monitoring items absent. Enable all nine at interval 2, allow 30 seconds settling, and measure another five minutes. Count shell CPU plus all monitoring helper and vendor child CPU (including exited processes) using process accounting or a dedicated session cgroup with cpu.stat; compare the delta as a percentage of one logical CPU. Require additional mean CPU below 2%. Record actual sampling counts by canonical source with test instrumentation, avoiding persistent measurement logs. Add an identical second display and a second authorized consumer; count remains one collection for each group at the fastest demanded interval. Change one interval to 1 then 60 seconds and verify the shared cadence and freshness. Remove one consumer and then all: the last source's periodic work stops within its configured interval and no helper or vendor child remains after reaping (fixture stuck-kernel guard tested separately).

Perform 100 add/remove or source-selection changes, returning to the same settled configuration. Measure PSS after the first and final settled configurations and assert final stays within 12%; inspect subscription, group, in-flight and delegate counts with test instrumentation. Exercise rapid source changes during outstanding requests, disable/re-enable modules, reload bar, disconnect/reconnect output, and remove all items. No stale generation result, duplicate delegate or abandoned demand may remain. Keep hardware fixture timing, test shell settings and background load equivalent between trials.

## 6. Configuration and privacy (SC-007)

Combine valid source/appearance overrides with invalid interval, precision, enum and malformed mount overrides. Verify named per-key fallback and all other valid values apply. For a valid but inaccessible explicit source verify unavailable instead of fallback. Change and reset each category by editing the test file and confirm the resolved output, original unknown keys, and remaining overrides. Restart with explicit GPU/fan/mount selection and verify selections persist. Check no measurements or history are written to isolated config/state/cache and no network activity is initiated by monitoring.

## Completion

Record fixture results, actual hardware coverage, collection timing, PSS and CPU accounting, focus checks, palette/contrast and first-use trial outcomes against the specification. Stop the test shell with `kill "$monitor_test_pid"`, exit its private bus, and clean only the temporary test directory. The hardware-dependent trials and quantitative resource targets are implementation acceptance gates.
