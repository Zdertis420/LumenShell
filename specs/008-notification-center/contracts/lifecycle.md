# Contract: Notification Lifecycle and Interruption Policy

Feature VII's native NotificationServer remains the only desktop notification endpoint. Accept notices only within its existing 256-active limit, and report capacity refusal without notice contents. Preserve the existing notification ID allocation, replacement observability, optional countdown and passive text capabilities.

## Native events and clear actions

- On accepted arrival, create one stable session sequence and insert a history record before deciding popup eligibility. Snapshot source, summary, body, urgency and receipt timestamp. Keep the native reference on the active wrapper only.
- Observe native change signals already handled in `Notice.qml`. Coalesce multi-property updates per event-loop turn, updating the existing row once. Flush its final display fields before processing a native close. Changed replacements restart a visible or suppressed notice's normal expiry interval, without changing its history position or creating a popup for a suppressed notice. Ordinary displaced, non-displayed notices keep their running deadline, and never-timed ordinary queued notices get the replacement's timeout on eventual presentation. Identical replacements remain subject to the native API limitation.
- Native expiry retains a closed history entry and its read state. Native popup dismissal retains a closed history entry and marks it read. Native sender withdrawal removes the record. On every native closure, retire the active wrapper and timer and release popup focus if necessary.
- Clearing from the center is distinct from popup dismissal. Set a clear-intent guard before calling `Notification.dismiss()` on an active record; remove the record exactly once and never recreate it from `closed`. Closed rows are removed locally. Native `closed(reason)` is authoritative, and no synthetic D-Bus closure is emitted. Clear-all snapshots sequence keys before clearing, including all active and closed retained rows. Reentrant closure or later arrivals cannot clear a different row.
- Limit closed entries (100 by default, 1–500) by original arrival order. Active entries are exempt, even when persistent and suppressed. Trim on closure and when the setting changes. Unload disposes all rows, timers and surfaces.

## Popup eligibility

| Center | DND | Urgency / bypass | Newly accepted or eligible active notice |
|---|---|---|---|
| Open | Either | Any | Suppressed, read, timer starts if not started |
| Closed | Off | Any | Existing Feature VII queue / display / critical priority |
| Closed | On | Ordinary / low | Suppressed, unread on arrival |
| Closed | On | Critical, bypass true | Existing critical popup behavior, unread on arrival |
| Closed | On | Critical, bypass false | Suppressed, unread on arrival |

Opening the center marks all rows read and suppresses all visible and waiting notices before obtaining keyboard focus. Enabling DND or disabling critical bypass suppresses newly ineligible notices. Set suppression before any stack reconciliation. A timed previously unpresented notice starts its timer at suppression using the existing positive sender/default milliseconds rule. A running timer is preserved. Zero sender timeout and unspecified critical timeout remain persistent. No suppression itself invokes `dismiss` or `expire`.

Suppression is irreversible for that logical notification; no replay when closing the center, disabling DND or enabling bypass. Observable replacements update the retained entry and restart the interval when suppressed as specified above. Incoming notices after closing center are eligible according to DND and urgency. A newly critical *ordinary eligible waiting* notice still follows Feature VII displacement rules; already suppressed notifications stay silent.

No duplicate notifications, closed events, diagnostics containing contents, stored history, network access, new service executable or global keyboard binding. Feature VII's accepted identical-replacement behavior remains in effect.
