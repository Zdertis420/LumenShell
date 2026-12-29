# Data Model: Desktop Notifications

| Entity | Fields and ownership |
| --- | --- |
| Native notification | Quickshell owns identity, text, urgency, sender timeout and D-Bus close events. |
| Notice | QML holds a reference to the tracked object, a presentation flag, an expiry timer and a monotonic elapsed timer for the optional remaining-time indicator. |
| Popup stack | QML owns visible order, fitted capacity, the configured target and the optional focused notice. |
| Preferences | The existing settings resolver owns saved placement, timeout and appearance overrides. |

New notices enter the arrival queue. Presentation starts the timer if needed. Critical displacement changes visible order and preserves the displaced notice's timer. The native close signal removes the notice from both lists. A visible replacement updates the same object and observable changes restart its timeout.
