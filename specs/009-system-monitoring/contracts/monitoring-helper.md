# Contract: Monitoring Helper Protocol 1

## Entry point

`scripts/bin/monitoring discover` and `scripts/bin/monitoring sample` accept one JSON document on stdin and return exactly one Foundation-compatible response on stdout. The shell uses the existing asynchronous Backend.run transport with a local helper name, args, request body, timeout and callback. No new socket or resident service is required. The helper is included in make build, lint and clean. Standalone discovery is available to users for source selection.

```json
{"ok":true,"protocol":1,"data":{}}
```

Invalid request/unsupported protocol yields `{"ok":false,"protocol":1,"error":{"code":"bad_input","message":"..."}}`. Normal missing/unsupported/denied metric is a successful envelope with an unavailable result. stderr uses existing diagnostic convention; no measurement logging on success. Never run shell-expanded commands or write hardware settings.

## Discover

Request fields: `protocol:1`, `domains` optional array from `cpu-sensors`, `gpus`, `mounts` (default all for standalone invocation). Return `sources` sorted by stable source ID, with each entry containing `id`, `label`, `deviceId` (nullable), `provider`, `metrics` (array of metric names), `association`, `rank` for deterministic auto-selection, and canonical observation `group`. Native sensors include a `readable` flag indicating whether the channel can be accessed unambiguously. Return `defaultGpuId` or null and per-domain availability/errors where applicable. No statfs or utilization sampling is required to list mounts or devices. Discover only requested domains during live monitoring, using safe read-only metadata and optional vendor discovery when applicable.

Example command after implementation:

```sh
printf '%s\n' '{"protocol":1,"domains":["cpu-sensors","gpus","mounts"]}' | scripts/bin/monitoring discover
```

Selection IDs use `gpu:pci:<domain:bus:slot.function>` for PCI GPUs, stable escaped device path for non-PCI GPUs, `sensor:<stable-device-id>:<driver>:<channel>` for identifiable temperature/fan channels, and `mount:<absolute location>` for mounts. Provider-only NVIDIA devices use `gpu:nvidia:<uuid>` when no canonical PCI identity exists. Treat IDs as opaque to callers; encode delimiters in identity components unambiguously. Never use hwmonN/cardN alone. Deduplicate DRM and NVIDIA representations by normalized PCI identity. For kernel devices without persistent device paths use a unique driver/device/channel identity if provable; report indistinguishable sources as ambiguous instead of mapping a persisted selector to the wrong device.

Choose CPU temperature from package-wide/die channels above individual core channels and other CPU-associated readings; rank known CPU physical temperature ahead of control-only readings. CPU automatic fan selection requires positive association, then stable ID order. GPU automatic temperature and fan selection chooses associated sensors deterministically (edge/core temperature before hotspot where labeled; measured RPM before relative speed). GPU auto device selection uses stable sorted GPU IDs with at least one advertised accessible metric; all three default GPU items use this same result, including where a metric for it is absent. Keep explicit source identity even when missing. Auto selection may change when the catalog changes, clearing old data.

## Sample

Request includes `protocol:1`, `group` (one canonical observation group), and `requests` array of `{metric, sourceId}` entries belonging to that group. `budgetMs` specifies the outer observation budget for bounding optional provider subprocesses. A CPU-group request may include `previous` (opaque prior baseline returned by this helper). For disk the source ID encodes the selected mount location. For provider-only GPU aggregate metrics use the GPU ID. For native sensor metrics use sensor ID. Requests must be resolved from known local identities rather than arbitrary readable paths. The helper validates group membership, source identity and allowed metric/unit pairs. Direct requests cannot read arbitrary files or invoke arbitrary external programs.

Example for aggregate memory:

```json
{"protocol":1,"group":"memory","requests":[{"metric":"ram","sourceId":"system:ram"},{"metric":"swap","sourceId":"system:swap"}]}
```

Success data includes `measurements` and optional `previous`. Each requested metric has exactly one result, even if unavailable. Example:

```json
{"ok":true,"protocol":1,"data":{"measurements":[{"metric":"ram","sourceId":"system:ram","sourceLabel":"RAM","state":"available","value":8589934592,"unit":"bytes","total":17179869184,"observedAtMs":1800000000000,"reason":null,"detail":null},{"metric":"swap","sourceId":"system:swap","sourceLabel":"Swap","state":"disabled","value":null,"unit":"bytes","total":0,"observedAtMs":null,"reason":"no_swap","detail":null}]}}
```

Illustrative numbers only. Available measurements carry actual observation time. No sample history.

| Group | Input / result |
|---|---|
| cpu | One aggregate proc/stat read. Return baseline (decimal-string counters and logical CPU count) on each valid counter read. First observation or delta reset yields pending, subsequent valid delta gives percent. Invalid counter read clears baseline. |
| memory | One proc/meminfo read, independently validate requested RAM and swap fields, return available/total bytes or disabled/unavailable. |
| sensor:<id> | One hwmon/thermal channel. Resolve stable ID against current device metadata; read only its allowed input and relevant fault fields; convert temperature to Celsius, measured fan to RPM. |
| gpu:<id>:drm | Read selected GPU's driver-exposed busy percentage when supported. Associated sensor reads use their independent sensor groups. |
| gpu:<id>:nvidia | One bounded NVIDIA CLI invocation with fixed query columns for requested fields plus identity. Prefer native hwmon RPM/temperature if available; validate returned identity and partial N/A separately. |
| gpu:<id>:intel | Bounded Intel GPU Tools structured sample for selected device, Render/3D class utilization. Kill/reap after complete valid post-baseline sample. |
| disk:<mount> | Validate mountinfo, local type, open descriptor/mount ID, Fstatfs, identity recheck. Return available and total bytes, never parent capacity if the mount disappears. |

Provider-specific parsing decisions are in [research](../research.md). If a GPU metric falls back from a native sensor to its driver CLI, the catalog must map it consistently and identify the actual reading. Explicit sensor selection cannot fall back to another sensor. Discovery and observation must not wake unrelated providers by repeatedly sampling unrequested metrics.

Reason codes include `initializing`, `counter_reset`, `missing_source`, `unsupported`, `permission_denied`, `invalid_reading`, `provider_unavailable`, `timeout`, `stale`, `no_swap`, `mount_not_local`, `mount_changed` and `ambiguous_source`. Nonavailable values are null, never substituted with zero. Unknown total remains null. Use validated finite numbers and checked unit arithmetic.

## Isolation and execution limits

The broker imposes the fastest active group interval as the maximum time from dispatch to deadline. Each vendor subprocess has an earlier internal deadline (reserve time for cleanup and envelope delivery). Use argument vectors, bounded stdout parsing, locale-independent CSV or JSON, process cancellation and Wait; ensure vendor child is terminated if its helper exits or is cancelled, including parent-death handling on Linux. Avoid remote filesystem probes, privileged operations or environment-dependent shell evaluation. A failed field does not invalidate other readable fields. No provider retry loop inside the helper; the broker schedules retry. Separate groups run concurrently where needed. Reap completed processes and quarantine an uninterruptible request until exit before launching another for that source. All state is returned to the caller or discarded at exit.

## Validation

Test malformed envelopes, source IDs, counter overflow/regression/hotplug, zero and negative readings, RAM/swap field independence, mountinfo escaping/stacked mounts/removal race, remote exclusions, hwmon renumbering and ambiguous labels, multiple GPU IDs, provider selection, CSV/JSON partial data and deadlines. Inject read/command dependencies in Go tests; production reads actual local system paths. Use black-box protocol tests with fixture-backed test doubles and a real local read when available.
