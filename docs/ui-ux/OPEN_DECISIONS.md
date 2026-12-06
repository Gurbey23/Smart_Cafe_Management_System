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
