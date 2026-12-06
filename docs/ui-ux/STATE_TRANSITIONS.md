# State transitions — proposed UI contract

| From | To | Trigger / actor |
|---|---|---|
| Cart | UNDER_REVIEW | Customer submits order |
| UNDER_REVIEW | PENDING_PAYMENT | Review completes (rule TBD) |
| PENDING_PAYMENT | PAID | Successful simulated payment |
| UNDER_REVIEW or PENDING_PAYMENT | CANCELLED | Deadline expires, subject to agreed timer scope |
| PAID | PREPARING | Barista starts preparation |
| PREPARING | READY | Barista confirms readiness |
| READY | DELIVERED | Waiter confirms delivery |

Failed payment must not produce a paid order; retry only while eligible. Status names and exact transitions require backend agreement. The incoming barista queue represents eligible paid orders.

| Table state | Transition |
|---|---|
| VACANT | OCCUPIED when the agreed occupancy event occurs (TBD) |
| OCCUPIED | VACANT after guests leave, cleaning is complete and waiter confirms |
| RESERVED | Display supported; creation and transition rules TBD |

Delivery does not release the table. Live map changes must reflect persisted state. Manager changes to price, stock, add-ons and QR codes are independent administrative actions.
