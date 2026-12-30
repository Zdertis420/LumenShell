# Data Model: System Monitoring Bar Modules

All collection state is session-only. Settings are persisted through the existing module configuration mechanism.

## Metric and Source

| Field | Type / meaning |
|---|---|
| metric | `cpu-load`, `cpu-temperature`, `cpu-fan`, `gpu-load`, `gpu-temperature`, `gpu-fan`, `ram`, `swap`, `disk` |
| sourceId | Stable opaque string. Fixed system identity for aggregate CPU/RAM/swap, GPU device ID, sensor ID or exact mount location as appropriate |
| label | Human-readable driver/device/channel or mount name; plain text |
| deviceId | Optional parent GPU or identifiable CPU/cooling device |
| provider | Kernel procfs, hwmon, thermal, DRM/sysfs, NVIDIA, Intel or local filesystem |
| capabilities | Metric types and native units the source advertises |
| identity | Canonical device path / PCI BDF / stable vendor identity / mount identity; used to verify a reading belongs to the source |
| association | CPU, GPU (specific device), shared/unknown cooling, or system resource |
| selectionRank | Deterministic automatic-selection priority; tie-break by stable source ID |

A GPU has zero or more temperature/fan sensors. Sensors may be selectable for explicit cooling assignment even without known association. A catalog lists only identifiable local sources and may describe unavailable capabilities. A missing explicit source is represented by its original selection rather than a substitute. A reported source ID never depends solely on a transient cardN/hwmonN index.

## Selection

| Field | Type / meaning |
|---|---|
| metric | One metric type |
| device | `auto` or stable GPU device ID for GPU items; omitted otherwise |
| sensor | `auto` or discovered sensor ID for temperature/fan items; omitted otherwise |
| mount | Absolute canonical mount location for disk (default `/`); omitted otherwise |

Explicit GPU and temperature selections must be compatible. Explicit fan selection may intentionally assign a shared/unknown fan to a CPU or selected GPU. GPU automatic defaults share one catalog selection. Disk mount identity is checked per observation, but the persisted user selection is its mount location, allowing remount at the same location.

## Subscription

| Field | Type / meaning |
|---|---|
| id | Opaque broker-local unique handle identity |
| owner | Loaded ModuleApi instance and its active contribution/consumer |
| selection | Validated selection described above |
| intervalSeconds | Integer 1–60, default 2 |
| generation | Changes when a selection or owner lifetime changes |
| canonicalKey | Resolved metric + source identity; unresolved keys retain selection until discovery |
| reading | Reactive immutable measurement snapshot |
| active | True from acquisition to release |

Several subscriptions may reference one canonical measurement. A provider observation can supply several measurements (RAM/swap from one proc read, NVIDIA metrics from one GPU query). A single active subscription can change selection or interval without leaking old demand. A hidden unavailable indicator retains its subscription so it can recover.

## Measurement

| Field | Type / meaning |
|---|---|
| metric, sourceId, sourceLabel | Actual observed metric and resolved source; unresolved explicit selection remains named |
| state | `pending`, `available`, `disabled` (swap only), `unavailable` |
| value | Finite normalized numeric value when available, null otherwise |
| unit | `percent`, `celsius`, `rpm`, `fan-percent`, or `bytes` as applicable |
| total | Optional finite total capacity in bytes, null if absent; for noncapacity measurements always null |
| detail | Optional provider-specific meaning (e.g. Render/3D busy or target fan percentage) |
| observedAtMs | Timestamp of valid observation (epoch ms), null when no valid reading |
| reason | Optional stable reason code for nonavailable states |

Available load percentages range 0–100; measured RPM and relative fan percentages are nonnegative (relative NVIDIA percentages may exceed 100). Celsius may be negative but must be physically meaningful and free from known sentinel values. Capacity values are nonnegative; availability cannot exceed known total. Use checked Go arithmetic; only safe finite JSON numeric values reach QML. Unknown total permits available-amount mode and prevents percentage mode. Zero with nonzero total is valid. Swap disabled carries value=null and total=0. Pending and unavailable never expose an old numeric value as current.

## Observation Group and CPU Baseline

A group owns an independent one-shot request and maps observed fields to canonical measurement keys. Groups separate CPU, memory, individual mount, independent sensor channels and GPU provider/device. The broker schedules the earliest due active demand and groups requests when they share an underlying observation. No overlapping collection for the same group; observe actual process exit before allowing replacement. The group holds its generation/request identity, current demand, next deadline, in-flight request guard and latest measurements. A CPU baseline contains the aggregate counters encoded as decimal strings and corresponding logical CPU count; the Go helper consumes and returns it without QML doing integer arithmetic.

## State transitions

| Event | Transition / result |
|---|---|
| First subscriber | Create demand, set pending, start required discovery or observation |
| Shared subscriber | Attach to same canonical result; if fresh enough publish immediately, else pending and schedule |
| Valid observation | Publish available or disabled snapshot to all matching live subscriptions |
| Failed/invalid/absent reading or missed deadline | Publish unavailable (initial CPU baseline may stay pending), clear numeric result, continue bounded retries |
| Measurement older than two requested intervals | Mark unavailable for that subscription, even if a collector is still in flight |
| Source returns | Rediscover if required, publish fresh valid observation within required deadline |
| Source or interval changes | Replace demand atomically; changed source becomes pending; old-generation responses are ignored |
| Subscriber removed, owner unloaded | Release its demand; update fastest remaining interval |
| Last demand removed | Stop its timer/collection, cancel and reap outstanding request, discard cached value/baseline and catalog when no dependent demand remains |

Diagnostics are emitted on state/reason changes or new explicit invalid selection, with the module and setting key where relevant. No periodic log of each successful value, no history and no file writes for measurement state.

## Monitoring Settings

Each of the nine module namespaces holds its independent selection, interval, availability policy, presentation, typography and shape settings as described in [settings](contracts/settings.md). The existing bar lists own placement. Configuration reload updates the existing subscription in place where possible. Invalid typed settings fall back via the existing configuration resolver; invalid source syntax or unhonorable appearance is diagnosed against the affected key with the documented runtime fallback. Syntactically valid but absent hardware selections remain retained.
