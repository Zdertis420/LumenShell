# Contract: Module Interface 1.5 — Shared Monitoring

## Compatibility and permission

Interface 1.5 adds an opt-in, read-only monitoring facade to each ModuleApi object. Existing 1.0–1.4 manifests and members remain compatible, including 1.4 module-local `api.shared` and existing bar slot facts. The new fixed manifest permission is `monitoring.read`. A module using this facade declares `"api":"1.5"` and the permission in its manifest. The registry advertises 1.5, and older hosts refuse newer required API versions by existing rules. Synchronize Go manifest validation, JSON schema, docs and tests. No controller protocol version change is necessary.

The facade exposes only normalized local measurements and requirement-driven source selection. As with other module permissions, this mediated interface is not an operating-system sandbox.

| Permission | Meaning |
|---|---|
| `monitoring.read` | Read shared local system measurements and discover monitoring sources |

## Module API

| Member | Contract |
|---|---|
| `api.monitoring.subscribe(metric, selection, intervalSeconds)` | Requires permission. Returns a reactive subscription handle immediately; null on denied or malformed arguments, plus a diagnostic. Creates demand only on successful acquisition. |
| `api.monitoring.sources(domains, callback)` | Requires permission. Requests an asynchronous source catalog for specified discovery domains; callback receives the catalog or an error result. One-shot catalog requests share in-flight discovery when possible, and are cancelled on module unload. No continuing sampling demand. |

Selection object, metric names, and measurement fields are defined in the [data model](../data-model.md). For fixed system metrics use an empty selection. A selection with omitted GPU/sensor fields defaults to auto. A disk omitted mount defaults to root. Invalid argument type/range is rejected without creating demand; the bundled module resolves documented configuration fallback before use. Source absence is a normal subscription state.

Handle members:

| Member | Contract |
|---|---|
| `reading` | Read-only reactive snapshot of the current Measurement. Initially pending unless a sufficiently fresh shared result exists. |
| `update(selection, intervalSeconds)` | Replace the subscription's selection/interval atomically. Returns true on valid update, false with no mutation on invalid arguments. A changed canonical source becomes pending immediately. |
| `release()` | Idempotently remove demand and disconnect the handle. Call when a contribution or consumer is destroyed. No observations after release. |

A consumer must release on destruction; the API additionally tracks all handles and one-shot callbacks for the owning loaded module, releasing them in unload/cancelAll even if a consumer failed to do so. Prevent stale callbacks after unload or generation change. The facade never exposes core objects, raw file paths for arbitrary access, writable measurement state or other subscribers.

## Scheduling and lifetime

- A single private Monitoring singleton owns canonical measurements, source catalogs and subscription lifetimes. Its timers schedule asynchronous Go helper work through Backend. Module QML only binds display state and invokes subscription/update/release. Grouping and identity rules follow the [helper contract](monitoring-helper.md).
- Resolve demand to shared canonical metric/source keys, coalesce aliases and references across modules and outputs. A group runs at the fastest interval needed by any of its current consumers. Publish matching result snapshots to all consumers. Track freshness per consumer; never deliver a stale snapshot as current. Resolve automatic GPU selection once per catalog generation for all default GPU subscriptions.
- Discover only domains needed by active subscriptions or explicit one-shot requests. During active hardware/mount demand refresh discovery at the fastest applicable interval, coalescing overlapping requests. Re-resolve on discovery changes and invalidate old-generation results. Keep static CPU and memory independent from discovery/provider failures.
- Each group has separate due time, one in-flight request and exit/reaping guard. Schedule immediate first read and subsequent due reads by deadline, avoiding overlaps and burst retries. CPU first baseline is pending; compute the next interval in Go. Use a fresh baseline after all CPU demand stops or invalidation. An interval change re-evaluates the next deadline and fastest group interval.
- On failed response or missed deadline, publish unavailable for affected fields only. Flush numeric value on source change or failure, and expire any result older than twice the subscriber's requested interval. Local scheduling must tolerate wall-clock correction/suspend (reset freshness and dispatch fresh samples if elapsed observation order is inconsistent).
- On last release, stop recurring work, cancel and reap its outstanding helper, and discard dependent catalog/measurement/baseline state. A request blocked in the kernel retains only its exit guard until actual exit; no duplicate is launched while that group remains blocked. Cancellation and timeout extension to Backend must preserve existing callers' completion semantics.
- Acquisition occurs for configured, instantiated contributions, including staged/dropped holders and hidden-unavailable items. Do not depend on `slot.anchorRect` or item visibility to determine demand, since staged/hidden items need a reading to become visible. Removing a list entry, disconnecting the last relevant display, disabling/reloading a module or unloading the bar releases its instances. Other consumers keep their subscriptions.
- Log explicit missing/inaccessible source setting transitions with module/key and helpful reason. Normal optional hardware absence is quiet. Rate-limit identical service errors until recovery/state change. Measurement values and history are never written to files or exported through the registry.

## Bar interface

The existing `bar/items` extension point and 1.4 slot facts supply direction, thickness, available size, font, padding, radius, text role and background color. Each monitoring module uses `contribute:bar` and `monitoring.read`. The contributed item is a passive Item and does not declare interactive behavior or use popup APIs. Default lists remain exactly as shipped after Feature VIII.

## Keyboard behavior

All monitoring modules declare no keyboard commands or popups and never take implicit focus. The existing bar focus command can still be bound deliberately to operate other interactive items. Example niri binding:

```kdl
binds {
    Mod+B { spawn "lumen" "modules" "call" "bar" "focus"; }
}
```

No default binding is installed. Escape behavior of existing bar popups and focus sessions is retained.

## Verification

Add an authorized fixture module consuming a shared source and a denied fixture without the permission. Verify access denial, old manifests, version advertising, API documentation matching, shared source collection, source change, fastest interval, source failure, module unload and last-demand stop. Update version-specific expectations for current-host tests while preserving explicit 1.0–1.4 compatibility fixtures and existing regression assertions.
