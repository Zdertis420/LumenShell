# Data Model: Notification Center

All content and read state belongs to the loaded `notifications` module. The native service remains the sole owner of sender identity and close signals. History is session-only.

## Entities

| Entity | Fields | Ownership and constraints |
|---|---|---|
| Native notice | `id`, app name, summary, body, urgency, sender timeout, native object reference | Quickshell owns identity and outcomes. Only accepted native objects are tracked; maximum 256 active. |
| Active notice wrapper | `sequence`, native `notification`, `displayed`, timing-started state, `suppressed`, timeout/remaining milliseconds, pending-clear flag | Main owns `Notice` objects. `sequence` is a strictly increasing session-local number, assigned once per accepted native arrival. Native ref is released on close. Suppression is sticky. |
| History entry | `sequence`, `source`, `summary`, `body`, `receivedAt` (local presentation of reception timestamp), `urgency`, `read`, `active`, `outcome` (empty while active, expired/dismissed when retained closed) | One row per accepted notice, newest-first original arrival order. Source falls back to Unknown application. Plain data only, no native references or sender actions in the model. |
| History store | `entries` (`ListModel`), `historyLimit`, derived `unreadCount`, `closedCount` | Owner-created `HistoryStore`. `historyLimit` applies only to closed entries. Maximum 256 active + 500 closed. Changes published incrementally by sequence. |
| Popup stack | Ordered `active` and `shown` lists; `focused` optional reference | Main owns the active list. Visible/ordinary waiting selection excludes suppressed notices. Existing critical displacement applies only to eligible notices. |
| Center presentation | `open`, invoking screen name/edge/optional anchor rectangle, configured named screen, resolved output, scroll anchor sequence/offset | Singleton per loaded module, lazily creates surfaces. Placement inputs live while source remains; if lost, choose usual fallback. Closing destroys view, keeps store. |
| Bell facade | `unreadCount`, `doNotDisturb`, `centerOpen`, `serviceState`, `toggleFromBell(slot)` | Owned by Main, referenced through the same module's `api.shared`. Per-bar visual instances read it; full history is never published in the registry. |
| Preferences | `historyLimit`, `doNotDisturb`, `allowCriticalDuringDnd`, center/bell appearance & placement | Existing manifest and config resolver, override-only. Defaults and constraints in [settings](contracts/settings.md). |

## State transitions

| Event | Native / presentation state | History and unread state |
|---|---|---|
| Accepted new native notice | Create one wrapper, track the native object; choose ordinary queue or suppression according to current policy. | Insert one row at front; unread iff center closed. |
| Ordinary waiting → displayed | Start expiry once if never timed; `displayed=true`. | Unchanged. |
| Critical displacement / geometry shrink | `displayed=false`; retain eligibility and started deadline. | Unchanged. |
| Center opens / newly ineligible during DND | Set sticky `suppressed=true`, clear displayed and focus, start normal timeout only if never started. | Preserve row, mark all read when center opens. |
| Center closes / DND ends | Suppressed notices remain active until native close; never requeue. | Unchanged. |
| Observable native replacement | Keep same wrapper and sequence. Update native lifetime according to [lifecycle contract](contracts/lifecycle.md). | Update same row's text/urgency, preserve receipt time and position; read iff center open for a changed replacement. |
| Native expiry | Stop timers, remove from active/shown, destroy wrapper once. | Mark record closed and expired; keep existing read state. Evict oldest closed records beyond configured limit. |
| Native popup dismissal | Stop timers and remove wrapper. | Retain closed/dismissed record and mark read, then trim. |
| Sender withdrawal | Stop timers and remove wrapper. | Remove entry and adjust unread count. |
| Explicit center clear | Mark clear intent before requesting native dismissal if active; use first observed native close outcome. | Remove row immediately; close handler must not recreate it. Closed row removal requires no native call. |
| Clear-all | Snapshot sequences, then clear each; later arrivals are outside snapshot. | Remove snapshot rows; preserve later arrivals and their read state. |
| Lower closed limit | Unchanged. | Trim oldest closed rows by original arrival order, never active rows. |
| Disable/reload/shutdown | Release surfaces and focus, stop timers and use existing native cleanup. | Destroy store and facade, discard all session data. |

## Invariants

- `shown` is a subset of active wrappers and contains no suppressed wrapper. Popup focus refers only to a currently shown notice. Center and notification popup focus cannot be active simultaneously.
- Active rows remain accessible irrespective of closed-history limit. Closed count is at most the configured limit; total count is at most 756. Every accepted active wrapper maps to exactly one retained active row except during explicit clearing or teardown.
- History order is arrival sequence descending; replacement, closing and read changes never change order. Read/unread count is derived from retained rows, including active rows. No underflow on eviction or repeated closure.
- A record cannot be recreated after explicit clear or sender withdrawal. Clear and native close serialize on the QML event loop; set the pending-clear flag before calling native `dismiss()` to handle synchronous re-entry.
- Closed rows hold no native object, timer or delegate reference. The list is virtualized and closing the center destroys its surface, delegates and optional backdrop. No content or read state goes to disk or external commands.
