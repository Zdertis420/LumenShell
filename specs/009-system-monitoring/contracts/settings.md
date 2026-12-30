# Contract: Monitoring Bar Modules and Settings

## Module and contribution IDs

Each module is bundled and enabled by default through normal module discovery, has API 1.5, a passive Main and one contribution to `bar/items`. None is included in the shipped bar lists. The existing short-name rule resolves the module's one contribution; the full form is also accepted.

| Module ID (short name) | Contribution ID | Metric | Default label / precision |
|---|---|---|---|
| bar-cpu-load | load | cpu-load | CPU / 0 |
| bar-cpu-temperature | temperature | cpu-temperature | CPU T / 0 |
| bar-cpu-fan | fan | cpu-fan | CPU Fan / 0 |
| bar-gpu-load | load | gpu-load | GPU / 0 |
| bar-gpu-temperature | temperature | gpu-temperature | GPU T / 0 |
| bar-gpu-fan | fan | gpu-fan | GPU Fan / 0 |
| bar-ram | ram | ram | RAM / 1 |
| bar-swap | swap | swap | Swap / 1 |
| bar-disk | disk | disk | Disk / 1 |

Every module declares permissions `contribute:bar` and `monitoring.read`. No helper declarations, extra privileges, extension points or commands are required. Independent disabling uses the existing `modules.<id>.enabled` override or controller module enable/disable. Placement uses existing bar lists, screens, edge and style.

## Metric settings

All settings live under `modules.<id>`. Manifest rules are scalar types with documented defaults; no new schema type or setting limit.

| Key | Type/range | Default | Applies to |
|---|---|---|---|
| refreshInterval | integer 1–60 (seconds) | 2 | all |
| label | string, max 64 | table above | all |
| precision | integer 0–3 | table above | all |
| showSource | boolean | false | all |
| unavailableBehavior | enum show, hide | show | all |
| unavailableLabel | nonempty string, max 64 | N/A | all |
| pendingLabel | nonempty string, max 64 | … | all |
| disabledLabel | nonempty string, max 64 | Off | swap |
| device | nonempty string, max 1024 | auto | GPU items |
| sensor | nonempty string, max 1024 | auto | CPU/GPU temperature and fan |
| mount | nonempty string, max 1024 | / | disk |
| temperatureUnit | enum celsius, fahrenheit | celsius | temperature |
| capacityFormat | enum available, percent, available-total | available | RAM, swap, disk |

Use source discovery output from the helper contract. Explicit device and sensor identifiers are opaque stable values. Mount is an absolute normalized location; reject relative, NUL-containing or otherwise malformed selector syntax with a key-specific diagnostic and default for that key. The Go selection validator handles semantic checks beyond the current scalar schema. Leave a syntactically valid unavailable source selected and report N/A, including an incompatible explicit device/sensor combination; never display a different device for an explicit selector. Source labels are computed from the actual source and shown when showSource is true. Keep labels plain text.

## Appearance settings (all nine modules)

Use existing per-item conventions for typography and background. Nullable defaults inherit the documented bar slot or shared Style token. All dimensions are logical pixels.

| Key | Type/range | Default / effective value |
|---|---|---|
| fontFamily | nullable string max 128 | bar font family |
| fontSize | nullable integer 1–96 | bar font size |
| fontWeight | nullable enum thin, light, regular, medium, semibold, bold, black | bar font weight |
| fontItalic | nullable boolean | bar font style |
| textRole | nullable semantic theme role | slot text role |
| backgroundRole | nullable semantic theme role | no item background, except required contrast fallback |
| backgroundOpacity | nullable number 0–1 | 1 when item background set |
| padding | nullable integer 0–64 | slot itemPadding, along bar |
| crossPadding | integer 0–64 | 0 |
| margin | integer 0–64 | 0 (item's own outer space along bar) |
| gap | nullable integer 0–64 | Style.spacing.xs between distinct parts |
| radius | nullable integer 0–64 | slot itemRadius |
| borderWidth | integer 0–16 | 0 |
| borderRole | semantic theme role | outline |
| borderOpacity | number 0–1 | 1 |
| minimumLength | nullable integer 0–512 | natural measured length |
| maximumLength | nullable integer 1–1024 | slot maxLength |
| alignment | enum start, center, end | center |
| showIcon | boolean | false |
| icon | string max 32 | empty |
| iconFontFamily | nullable string max 128 | resolved text family |
| iconSize | nullable integer 1–96 | resolved text size |
| iconRole | nullable semantic theme role | resolved text role |

Semantic theme role values use the same enumeration as existing bar manifests. Reuse the project's font validation and contrast calculation approach. Validate installed font family and the effective foreground/background, including translucent bar styles. Use readable theme-role fallbacks and name affected keys if a requested pair has insufficient contrast. No fixed colors or visual numbers in the QML outside documented semantic/structural constants. If a length, padding or font combination cannot fit the bar, use the existing per-key fallback/limit reporting rules, honoring all other valid values. Avoid repeating diagnostics for an unchanged condition.

## Presentation

- CPU/GPU utilization displays percent with the sign. CPU/GPU temperatures use °C or °F. CPU fan and measurable GPU fan use RPM. A relative GPU fan reading uses percent and an identifying relative/target fan label when applicable; never convert it to RPM. Provider-specific GPU load meaning is documented.
- Capacity displays available bytes in automatically scaled binary B, KiB, MiB, GiB, TiB, PiB or EiB units with configured precision, available percent, or available/total. For available-total choose a common unit based on total if known; when total is unknown use available amount plus an explicit unavailable total. Use a meaningful unavailable state for percentage without a positive total. Conversion uses 1024 and percent uses available/total × 100. Disabled swap uses its own label even if capacity format is percent. Fully occupied swap/filesystem and stopped fans display valid zero values. Pending uses pendingLabel; failed/stale/missing uses unavailableLabel (or zero-size hidden state when configured).
- Each item indicates metric identity through label, value and unit; source identity can be displayed via showSource. Preserve accessible plain-text description with metric, unit, source and state even with custom labels or icon.
- Horizontal bar uses compact inline text; vertical bar stacks label, value and unit as needed, with readable default labels/values at default bar thickness. Keep text upright, wrap natural segments such as long default labels, and fit available size following existing slot and overflow behavior. Custom lengthy labels use wrapping/elision as appropriate with key-specific fallback for unhonorable settings.
- No click action, popup, hover focus or keyboard command. A hidden unavailable item still needs its active subscription to recover; removing or disabling it releases demand.
- Changes to appearance, units, labels and placement apply within one second. Selection changes invalidate the old measurement immediately and obtain the new one according to its refresh interval. No preference write occurs during collection or automatic source selection.

## Configuration example

```json
{
  "modules": {
    "bar": {
      "left": ["bar-cpu-load", "bar-cpu-temperature", "bar-gpu-load", "bar-ram"],
      "right": ["bar-disk", "bar-swap", "bar-sound", "bar-battery", "notifications/bell"]
    },
    "bar-cpu-load": {"refreshInterval": 1},
    "bar-cpu-temperature": {"temperatureUnit": "fahrenheit"},
    "bar-ram": {"capacityFormat": "available-total"},
    "bar-disk": {"mount": "/", "showSource": true}
  }
}
```

Replace only the desired list/setting overrides. Reset by removing the key, preserving unrelated and unknown keys. Existing style and bar placement settings remain available. Full source-selection examples in docs/monitoring.md must use discovered IDs rather than assuming a particular machine's GPU or fan names.
