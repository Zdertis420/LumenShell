# Desktop notifications

Lumen receives desktop notifications through Quickshell. Popups show plain text and leave the keyboard with the active application. Click × to dismiss a popup.

## Notification center

Click the default bar bell or run `lumen modules call notifications toggle-center` to review the newest-first session history. Opening the center marks all entries read and suppresses visible, waiting and incoming popups. Closing it restores eligibility for subsequent notices. Previously suppressed notices stay silent. A changed replacement updates its existing row and becomes unread while the center is closed.

The center retains expired and dismissed notices, while a sender withdrawal removes its entry. Remove an active row to request native dismissal, or remove a closed row locally. Clear all removes the entries present when the action is invoked. History is session-only and resets on module reload, disable or exit. The `historyLimit` applies only to closed entries (100 by default, 1–500); up to 256 active notices remain accessible. History, message contents and read state are never saved in preferences.

Do not disturb is off by default. Switch it on in the center to silence ordinary popups. `allowCriticalDuringDnd` defaults to true, allowing critical popups when the center is closed. Suppressed timed notices keep their running deadline, or start one if they were waiting. Persistent notices remain active. The DND switch saves the explicit preference and removes the override when returning to the default. The bell reflects the resolved state on every bar.

Choose a display using `centerScreen`; an empty setting follows the invoking bell or the focused output. A missing named target falls back to the focused output and restores the named display when it returns. If the focused output is unavailable, the first available display is used. On niri the asynchronous `modules focused-output` helper (protocol 1) returns just the local compositor's focused output name. `centerAnchor` defaults to `auto`, placing inward from the invoking bar edge or top-right without a valid bell anchor. It also accepts the four corners and four edge centers. `centerOffsetX` and `centerOffsetY` independently offset placement. The default center dimensions are 420 × 520 logical pixels, fitted to the usable area. `centerCloseOnOutside` defaults to true and closes the panel on an outside click on its display; disabling it permits pointer pass-through. Escape and Close release keyboard focus.

The default right bar list includes `notifications/bell` (short name `notifications`). Existing explicitly configured lists stay as they are. The center works without the bar. Bind it deliberately in niri, for example:

```kdl
Mod+Shift+N { spawn "lumen" "modules" "call" "notifications" "toggle-center"; }
```

The `focus` command for the ordinary popup stack remains available and does nothing while the center is open.

### Center and bell settings

Settings live under `modules.notifications`, alongside the existing popup settings. The complete [settings table](../specs/008-notification-center/contracts/settings.md) documents all 76 additions, defaults, ranges, nullable overrides, color roles and font weights. The manifest is the validated source of defaults.

| Group | Settings |
|---|---|
| History and interruption | `historyLimit`, `doNotDisturb`, `allowCriticalDuringDnd` |
| Placement and input | `centerAnchor`, `centerScreen`, `centerOffsetX`, `centerOffsetY`, `centerWidth`, `centerHeight`, `centerCloseOnOutside` |
| Panel and rows | `centerMargin`, `centerPadding`, `centerGap`, `centerRowGap`, `centerRadius`, `centerRowRadius`, `centerBorderWidth`, `centerRowPadding`, `centerBodyPreviewLines` |
| Color and opacity | `centerSurfaceRole`, `centerTextRole`, `centerMutedRole`, `centerRowRole`, `centerUnreadRole`, `centerCriticalRole`, `centerBorderRole`, `centerActionRole`, `centerActionTextRole`, `centerSurfaceOpacity`, `centerRowOpacity` |
| Typography | `centerHeading`, `centerSource`, `centerTitle`, `centerBody`, `centerTimestamp`, `centerControl`, each with `FontFamily`, `FontSize`, `FontWeight`, `FontItalic` |
| Bell | `bellSize`, `bellStrokeWidth`, `bellPadding`, `bellRadius`, `bellGap`, `bellRole`, `bellDndRole`, `bellUnavailableRole`, `bellBackgroundRole`, `bellBackgroundOpacity` |
| Badge | `bellBadgeRole`, `bellBadgeTextRole`, `bellBadgeRadius`, `bellBadgePadding`, `bellBadgeFontFamily`, `bellBadgeFontSize`, `bellBadgeFontWeight`, `bellBadgeFontItalic` |
| Optional bell glyphs | `bellIcon`, `bellDndIcon`, `bellUnavailableIcon`, `bellIconFontFamily` |

Unset appearance values inherit shared style tokens or bar slot facts. Theme roles and opacity update live, with readable theme fallbacks and content-free warnings for unavailable fonts, inadequate contrast or invalid offsets. The bell shows native availability separately from unread status. `lumen modules show notifications` reports `notification service: available`, `unavailable` or `unknown`, independently of the registry lifecycle state. A competing native service is left alone and Quickshell retries on release.

## Popup settings

Set overrides under `modules.notifications` in the Lumen configuration. `anchor` defaults to `top-right` and accepts the four corners and four edge centers. An empty `screen` lets the compositor choose an output. Set an output name to pin the stack. `offsetX` and `offsetY` move the stack within the usable area.

`maxVisible` defaults to three. `defaultTimeoutMs` defaults to 5000. Notices wait until a slot opens. A critical notice can take the oldest visible noncritical notice's slot. A displaced notice keeps its timer.

Set `timerStyle` to `text` for remaining seconds, `line` for a shrinking progress line, or `circle` for a circular countdown. The default is `none`. Persistent notices have no indicator. The countdown follows the notice's actual expiry, including live replacements and time spent waiting after displacement.

```json
{"modules":{"notifications":{"timerStyle":"line","timerThickness":3,"timerRole":"primary"}}}
```

`timerRole` and `timerTrackRole` select theme colors. `timerThickness`, `timerSize` (circle diameter), `timerRadius` (line corners) and `timerGap` control the indicator geometry. Text uses `timerTextSize`, `timerFontFamily`, `timerFontWeight` and `timerFontItalic`.

The manifest lists size, margin, padding, gap, radius, border, font and color role settings with their defaults. Lumen uses the current theme and shared style settings. `fontFamily` sets the common typeface. The `source`, `title`, `body` and `control` text roles each accept a `FontFamily`, `FontWeight` and `FontItalic` suffix (for example `titleFontWeight` or `bodyFontItalic`) and a `Size` suffix. Unavailable fonts and colors with insufficient contrast fall back and produce a warning naming the setting.

To dismiss with the keyboard, bind the focus command in niri, then press Escape when the popup has focus:

```kdl
Mod+Shift+P { spawn "lumen" "modules" "call" "notifications" "focus"; }
```

Only one notification service can receive notices on a session bus. Quickshell reports a conflict in its log and retries when the competing service releases the name.

Replacing a visible notification with changed properties restarts its timer. An identical replacement can keep the original deadline due to Quickshell's native notification API.
