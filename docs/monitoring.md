# System monitoring bar modules

Add any of these nine passive items to the existing bar lists. The default bar layout remains as configured by Lumen. Each item can be enabled, disabled and styled independently.

| Item ID | Reading |
|---|---|
| `bar-cpu-load` | Aggregate CPU busy time as a percentage of total logical CPU capacity |
| `bar-cpu-temperature` | CPU temperature (°C or °F), including control temperature when identified as such |
| `bar-cpu-fan` | Selected cooling fan speed, RPM |
| `bar-gpu-load` | Selected GPU's reported utilization |
| `bar-gpu-temperature` | Selected GPU temperature (°C or °F) |
| `bar-gpu-fan` | Measured RPM or provider target speed percentage where RPM is unavailable |
| `bar-ram` | Available physical memory, using MemAvailable |
| `bar-swap` | Unused capacity of all enabled swap areas |
| `bar-disk` | Space available to ordinary users on a local mount |

CPU load compares successive aggregate counter readings (idle and iowait excluded from busy time, steal included). AMD GPU load uses the driver-reported utilization. NVIDIA uses optional nvidia-smi for supported metrics; the relative fan percentage is a target speed, not an actual RPM measurement. Intel GPU Tools can provide Render/3D busy percentage on supported devices with readable performance counters. A GPU or sensor may expose only some metrics.

## Select sources

From the Lumen repository after `make build`:

```sh
printf '%s\n' '{"protocol":1}' | scripts/bin/monitoring discover
```

Use the returned GPU and sensor IDs as opaque strings. Sensor labels, hardware association and provider are included. A physical CPU package/die sensor is preferred automatically; Tctl may be a thermal-control reading. Fan channel numbers alone do not identify CPU cooling, so explicitly select a known cooling fan when the automatic choice is unavailable. GPU defaults share the same device, and a selected temperature or fan sensor identifies its own source. A valid missing explicit source remains selected and becomes available again automatically when the device returns.

```json
{
  "modules": {
    "bar": {
      "left": ["bar-cpu-load", "bar-cpu-temperature", "bar-gpu-load", "bar-ram"],
      "right": ["bar-disk", "bar-swap", "bar-sound", "bar-battery", "notifications/bell"]
    },
    "bar-cpu-load": {"refreshInterval": 1},
    "bar-ram": {"capacityFormat": "available-total"},
    "bar-disk": {"mount": "/", "showSource": true}
  }
}
```

The `device` and `sensor` settings default to `auto`. For disk, set `mount` to an exact local mount location (default `/`). An unmounted removable filesystem is unavailable until remounted at that location. Remote filesystems are excluded.

## Settings

Settings live under the item's module ID in the existing user configuration. They reload live; remove an override to restore its default. Source updates clear the prior value. An explicit source that is temporarily unavailable retains its selector. Invalid values fall back per key with a diagnostic.

| Setting | Default / values |
|---|---|
| refreshInterval | 2 seconds, whole number 1–60 |
| label, precision | Metric-specific label, 0 decimal places for load/temperature/fan, 1 for capacity (range 0–3) |
| showSource | false |
| unavailableBehavior | show or hide, default show |
| unavailableLabel, pendingLabel | N/A, … |
| disabledLabel (swap) | Off |
| device (GPU), sensor (temperature/fan) | auto or exact discovered ID |
| mount (disk) | / or exact local mount |
| temperatureUnit | celsius or fahrenheit |
| capacityFormat | available (binary bytes scaled automatically), percent or available-total |
| fontFamily, fontSize, fontWeight, fontItalic | inherit bar font |
| textRole, backgroundRole, backgroundOpacity | inherit bar text and surface, optional own background |
| padding, crossPadding, margin, gap, radius | inherit bar padding/radius and style gap, crossPadding and margin default 0 |
| borderWidth, borderRole, borderOpacity | 0, outline, 1 |
| minimumLength, maximumLength, alignment | natural/available length, center |
| showIcon, icon, iconFontFamily, iconSize, iconRole | false, empty, inherit text style |

All dimensions use logical pixels. The indicators follow horizontal and vertical bars, current styles and theme. Unavailable data displays N/A by default, pending first observations display …, and disabled swap displays Off. Zero utilization, stopped fans, and full capacity are legitimate readings. Changes to appearance do not write extra settings.

Measurements are collected on demand through the shared interface. Removing all configured consumers stops collection, and displaying the same source on multiple outputs shares the reading.

## Keyboard behavior

Monitoring items have no commands, popups or implicit keyboard focus. The existing bar focus command remains available for interactive items. For example, the user may deliberately bind it in niri:

```kdl
binds {
    Mod+B { spawn "lumen" "modules" "call" "bar" "focus"; }
}
```

See the [complete settings contract](../specs/009-system-monitoring/contracts/settings.md) and [monitoring API](../specs/009-system-monitoring/contracts/module-api-1.5.md) for module authors.
