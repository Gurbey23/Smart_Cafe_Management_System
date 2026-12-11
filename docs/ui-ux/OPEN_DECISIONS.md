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

# Open decisions for team review

| Topic | Decision required |
|---|---|
| Review/payment | Confirm UNDER_REVIEW vs PENDING_PAYMENT, review actor and transition conditions. |
| Timer | Choose 3 or 5 minutes, start event, shared or separate deadlines, retry and expiry behavior. |
| Occupancy | Define when a table becomes occupied and how concurrent sessions are handled. |
| Reservation | Confirm who can create/release reservations; no customer booking assumed. |
| QR renewal | Define old QR and four-digit code invalidation and active session behavior. |
| Product deletion | Preserve historical order data; agree archive vs deletion. |
| Stock | Define low-stock threshold, units and concurrent purchase behavior. |
| Staff access | Technical document describes authenticated staff; dedicated login screens are not included in this design set. Confirm shared authentication UI. |
| Sample content | Confirm product prices, calories, allergen metadata and physical table layout. |

These are unresolved decisions or implementation questions, not approved new requirements. The mock payment, AI replies and timer in the prototype are illustrative. Verify affected UAT expectations after agreement.
