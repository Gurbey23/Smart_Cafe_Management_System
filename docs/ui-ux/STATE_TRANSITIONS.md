# Revision notice

The following final revision requirements supersede conflicting statements in the retained baseline below.

- Smart Café; single floor, 12 tables; mobile navigation includes My Orders.
- Shared table timer: 5 minutes, one 3-minute extension, waiter notification after 8 minutes without a paid order. Hide timer after first paid order. Individual payment timeout cancels that order, not the table session.
- Paid → Preparing → Ready → Served. Active paid/preparing/ready orders prevent Mark Vacant. Barista sees paid orders only, no table timer alerts.
- 17 products in 5 categories; updated prices: Cappuccino 180, Iced Oat Latte 210, Americano 155, San Sebastian Cheesecake 275, Almond Croissant 195 TRY. Other current prices and stock quantities require confirmation.
- Add-ons: Almond Milk 45, Oat Milk 45, Extra Espresso Shot 50, Vanilla Syrup 35 TRY.
- Manager stock/add-on save returns to its own section.

---

## Retained baseline (historical)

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
