# Contract: Notification Center Settings and Presentation

All settings use `modules.notifications` and the existing module manifest and override-only resolver. Existing popup keys, values and semantics remain available. Unset nullable visual settings follow shared style or bar slot facts. The following additions keep the total below 128 manifest settings.

## Behavior and placement

| Key | Default | Type / behavior |
|---|---|---|
| `historyLimit` | 100 | Integer 1–500; closed records only, newest first. |
| `doNotDisturb` | false | Boolean; center toggle saves an explicit override and resets the key for the default. |
| `allowCriticalDuringDnd` | true | Boolean; applies only while center closed. |
| `centerAnchor` | `auto` | `auto`, `top-left`, `top-center`, `top-right`, `left-center`, `right-center`, `bottom-left`, `bottom-center`, `bottom-right`. |
| `centerScreen` | empty | String max length 64; named output overrides invocation; empty selects invoking bell output or the focused-output fallback sequence below. |
| `centerOffsetX`, `centerOffsetY` | 0 | Signed logical pixels, integers −4096…4096; fall back per axis when invalid for resolved panel. |
| `centerWidth` | 420 | Integer 120–2048 logical pixels, fitted to usable width. |
| `centerHeight` | 520 | Integer 120–2048 logical pixels, fitted to usable height. |
| `centerCloseOnOutside` | true | Boolean; consume outside click and close on the resolved panel display if true, pointer pass-through if false. |

## Panel appearance

All pixel measures are logical pixels and are constrained by available area. Nullable values fall back to the listed token.

| Key | Fallback / default | Validation |
|---|---|---|
| `centerMargin`, `centerPadding` | spacing.lg, spacing.md | Integers 0–256, 0–128 |
| `centerGap`, `centerRowGap` | spacing.sm, spacing.xs | Integers 0–128 |
| `centerRadius`, `centerRowRadius` | radius.lg, radius.md | Integers 0–128 |
| `centerBorderWidth` | border.thin | Integer 0–16 |
| `centerRowPadding` | spacing.sm | Integer 0–128 |
| `centerBodyPreviewLines` | 3 | Integer 1–20; deliberate expand/collapse reveals retained full text |
| `centerSurfaceRole` | `surface` | Theme role |
| `centerTextRole`, `centerMutedRole` | `onSurface`, `onSurfaceVariant` | Theme roles |
| `centerRowRole`, `centerUnreadRole`, `centerCriticalRole` | `surfaceVariant`, `primary`, `error` | Theme roles (unread and critical indicators use accents) |
| `centerBorderRole` | `outline` | Theme role |
| `centerActionRole`, `centerActionTextRole` | `primary`, `onPrimary` | Theme roles |
| `centerSurfaceOpacity`, `centerRowOpacity` | 1 | Numbers 0–1 |

Each of the six text roles `Heading`, `Source`, `Title`, `Body`, `Timestamp`, `Control` has four nullable keys `center<Role>FontFamily`, `center<Role>FontSize`, `center<Role>FontWeight`, `center<Role>FontItalic`. Family is a string max length 128 (shared style family when unset); size is integer 1–96 logical pixels (heading uses title token, source/timestamp caption token, remaining roles body token); weight enum `thin`, `light`, `regular`, `medium`, `semibold`, `bold`, `black` (heading/title bold, other roles regular); italic is boolean (false when unset). Buttons, separators, scroll indicator and row shapes reuse the resolved center/row spacing, radius, border, typography and color settings rather than hardcoded appearance values.

## Bell appearance

Default bell is a theme-colored Qt Quick shape with readable unread badge, distinct DND and unavailable states. All counts up to 756 are represented, with accessible descriptions including exact count and status. Follow bar slot font, padding, radius, thickness and horizontal/vertical constraints. Fit content within slot bounds; respect the existing bar's dropping behavior.

| Key | Fallback / default | Validation |
|---|---|---|
| `bellSize` | slot font pixel size | Nullable integer 8–128 |
| `bellStrokeWidth` | border.thin | Nullable integer 1–16 |
| `bellPadding`, `bellRadius` | slot itemPadding, itemRadius | Nullable integers 0–64 |
| `bellGap` | spacing.xs | Nullable integer 0–64 |
| `bellRole` | slot textRole | Nullable theme role |
| `bellDndRole`, `bellUnavailableRole` | `tertiary`, `outline` | Theme roles |
| `bellBackgroundRole`, `bellBackgroundOpacity` | null (inherit bar), 1 | Nullable theme role, opacity 0–1 |
| `bellBadgeRole`, `bellBadgeTextRole` | `primary`, `onPrimary` | Theme roles |
| `bellBadgeRadius`, `bellBadgePadding` | radius.sm, spacing.xs | Nullable integers 0–64 |
| `bellBadgeFontFamily`, `bellBadgeFontSize`, `bellBadgeFontWeight`, `bellBadgeFontItalic` | slot font family, caption token, slot weight/italic | Nullable; same validation as center text roles |
| `bellIcon`, `bellDndIcon`, `bellUnavailableIcon` | null (built-in theme-colored shapes) | Nullable strings, max length 16; optional glyph override |
| `bellIconFontFamily` | slot font family | Nullable string, max length 128 |

The settings list adds 10 behavior/placement keys, 20 panel keys, 24 text-role keys and 22 bell keys (76 additions; existing 45 gives 121). Use exact semantic role enum from the existing manifests. Appearance values unavailable at runtime (for example unknown font or offset outside usable area) fall back by key with a content-free warning. Check text contrast of all visible text on the resolved backgrounds, including badge and controls. For alpha backgrounds use worst-case contrast across light/dark underlying surfaces; restore an opaque, readable theme fallback if needed and name the relevant override. Inherit tokens and reusable notification color/font resolution without adding an external icon/font dependency.

## Presentation, focus and placement

Live niri testing showed that null-screen selection did not consistently choose the focused output. The 1.4 `api.modules.focusedOutput(callback)` query uses the existing asynchronous helper boundary (`modules focused-output`, protocol 1, data `{ "name": "<output>" }`, empty name when unknown). The module validates the returned name against the current screen list and falls back to the first available output. No primary display is exposed by this Wayland platform.

- Header shows notification center title, do-not-disturb toggle, clear-all and close. A scrollable newest-first list shows source, time, summary, plain-text body and urgency, read state, active state where useful, and per-row removal. Distinguish unread and urgency using accessible text/shape as well as color. Long content can expand on demand. Empty state disables clear-all. Show unavailable/unknown service state separately from zero unread.
- Use a valid named display first. Only with an empty named target may an available invoking bell select its display. Otherwise select the focused available display, then an available primary display if the platform identifies one, then an available compositor-selected display or the first available display. Restore a missing named target when it returns and report the unavailable setting. Delegate to null-screen compositor selection only where live tests verify this ordering; otherwise resolve explicit available-screen facts using native APIs where available. If compositor-specific querying is required, route it through a documented, versioned Go abstraction using the existing asynchronous backend interface. Wayland may have no primary display. If all screens disappear, close surfaces and keep session state. When named target differs from invoking bell output or no valid bell geometry is available, `auto` falls back to top-right. Keep the chosen display while open unless user invokes another bell, changes placement or display is lost.
- Use compositor-provided usable dimensions from a four-sided Normal-exclusion overlay. Explicit anchors use the existing eight-anchor placement convention. In auto mode, align inward from the invoking edge using the bell's along-edge center normalized to full screen and mapped into the usable axis, then clamp. Resolve offsets independently and shrink the panel when needed. Preserve the list model and scroll anchor through geometry/appearance changes. Follow display scale, bar edge and style changes.
- Content window exists only while open, with panel-only input mask and no reserved area. Optional full-output non-keyboard backdrop (`ExclusionMode.Ignore`, top layer behind center overlay) on the same display consumes outside clicks and closes. It is absent when `centerCloseOnOutside` is false. Other displays remain interactive. Clicking another bell relocates when targeting is automatic. Verify stacking against the actual niri compositor, including reserved bar areas.
- Deliberate bell activation or `toggle-center` opens and grants keyboard focus. Close control, Escape, toggle and optional outside-click close release focus. Center controls support ordinary keyboard interaction while open. Suppression clears any existing popup focus before opening center. No default binding. Do-not-disturb toggle reflects resolved configuration; pending/failed writes preserve or restore resolved state and report failure without exposing notification content.
