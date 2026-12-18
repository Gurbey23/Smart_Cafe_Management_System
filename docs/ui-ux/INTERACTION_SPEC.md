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

# Interaction specification

Navigation below is extracted from the delivered HTML prototype. Actions are simulation controls in the side panel, not native SVG hotspots. Backend actions require validation, authorization and success/error feedback.

## Mobile

| Source | Action | Destination |
|---|---|---|
| mobile:welcome | Enter table code | mobile:table-code |
| mobile:welcome | Scan QR | mobile:qr-scanner |
| mobile:qr-scanner | Successful scan | mobile:digital-menu |
| mobile:qr-scanner | Enter code | mobile:table-code |
| mobile:table-code | Continue | mobile:digital-menu |
| mobile:table-code | Invalid code demo | mobile:invalid-code |
| mobile:invalid-code | Try again | mobile:table-code |
| mobile:digital-menu | View product | mobile:product-details |
| mobile:digital-menu | Allergen filters | mobile:allergen-filters |
| mobile:digital-menu | AI Assistant | mobile:ai-assistant |
| mobile:digital-menu | View cart | mobile:shopping-cart |
| mobile:digital-menu | Table map | map:customer-table-map |
| mobile:digital-menu | My order | mobile:order-tracking |
| mobile:product-details | Add to cart | mobile:shopping-cart |
| mobile:product-details | Back to menu | mobile:digital-menu |
| mobile:allergen-filters | Apply filters | mobile:filtered-menu |
| mobile:allergen-filters | Cancel | mobile:digital-menu |
| mobile:filtered-menu | View product | mobile:product-details |
| mobile:filtered-menu | Clear filters | mobile:digital-menu |
| mobile:ai-assistant | Send message | mobile:ai-recommendations |
| mobile:ai-assistant | Back | mobile:digital-menu |
| mobile:ai-recommendations | View product | mobile:product-details |
| mobile:ai-recommendations | Back | mobile:ai-assistant |
| mobile:shopping-cart | Place order | mobile:under-review |
| mobile:shopping-cart | Continue shopping | mobile:digital-menu |
| mobile:under-review | Continue to payment | mobile:payment |
| mobile:under-review | Simulate timeout | mobile:time-expired |
| mobile:payment | Pay — success | mobile:order-confirmed |
| mobile:payment | Simulate failure | mobile:payment-failed |
| mobile:payment | Simulate timeout | mobile:time-expired |
| mobile:payment-failed | Try again | mobile:payment |
| mobile:payment-failed | Cancel | mobile:digital-menu |
| mobile:order-confirmed | Track order | mobile:order-tracking |
| mobile:order-confirmed | Menu | mobile:digital-menu |
| mobile:time-expired | Return to menu | mobile:digital-menu |
| mobile:order-tracking | Return to menu | mobile:digital-menu |

## Web

| Source | Action | Destination |
|---|---|---|
| web:welcome | Enter table code | web:digital-menu |
| web:welcome | Invalid code demo | web:invalid-table-code |
| web:invalid-table-code | Try again | web:welcome |
| web:digital-menu | View product | web:product-details |
| web:digital-menu | Allergen filters | web:allergen-filters |
| web:digital-menu | AI Assistant | web:ai-assistant |
| web:digital-menu | View cart | web:shopping-cart |
| web:digital-menu | Table map | web:live-table-map |
| web:digital-menu | My order | web:order-tracking |
| web:product-details | Add to cart | web:shopping-cart |
| web:product-details | Back to menu | web:digital-menu |
| web:allergen-filters | Apply filters | web:filtered-menu |
| web:allergen-filters | Cancel | web:digital-menu |
| web:filtered-menu | View product | web:product-details |
| web:filtered-menu | Clear filters | web:digital-menu |
| web:ai-assistant | Send message | web:ai-recommendations |
| web:ai-assistant | Back | web:digital-menu |
| web:ai-recommendations | View product | web:product-details |
| web:ai-recommendations | Back | web:ai-assistant |
| web:shopping-cart | Place order | web:under-review |
| web:shopping-cart | Continue shopping | web:digital-menu |
| web:under-review | Continue to payment | web:mock-payment |
| web:under-review | Simulate timeout | web:time-expired |
| web:mock-payment | Pay — success | web:order-confirmed |
| web:mock-payment | Simulate failure | web:payment-failed |
| web:mock-payment | Simulate timeout | web:time-expired |
| web:payment-failed | Try again | web:mock-payment |
| web:payment-failed | Cancel | web:digital-menu |
| web:order-confirmed | Track order | web:order-tracking |
| web:order-confirmed | Menu | web:digital-menu |
| web:time-expired | Return to menu | web:digital-menu |
| web:order-tracking | Return to menu | web:digital-menu |
| web:live-table-map | Return to menu | web:digital-menu |

## Map

| Source | Action | Destination |
|---|---|---|
| map:customer-table-map | Select table | map:customer-table-details |
| map:customer-table-map | Menu | mobile:digital-menu |
| map:customer-table-details | Close | map:customer-table-map |
| map:staff-table-map | Select table | map:staff-table-details |
| map:staff-table-map | Waiter dashboard | waiter:waiter-dashboard |
| map:staff-table-details | Mark as vacant | map:mark-as-vacant |
| map:staff-table-details | Back | map:staff-table-map |
| map:mark-as-vacant | Confirm vacant | map:staff-table-map |
| map:mark-as-vacant | Cancel | map:staff-table-details |

## Waiter

| Source | Action | Destination |
|---|---|---|
| waiter:waiter-dashboard | View ready orders | waiter:ready-orders |
| waiter:waiter-dashboard | Tables | waiter:table-management |
| waiter:ready-orders | Select order | waiter:order-details |
| waiter:ready-orders | Empty queue demo | waiter:no-ready-orders |
| waiter:order-details | Mark as delivered | waiter:confirm-delivery |
| waiter:order-details | Back | waiter:ready-orders |
| waiter:confirm-delivery | Confirm | waiter:delivery-success |
| waiter:confirm-delivery | Cancel | waiter:order-details |
| waiter:delivery-success | Back to orders | waiter:ready-orders |
| waiter:table-management | Select cleaned table | map:staff-table-details |
| waiter:table-management | Dashboard | waiter:waiter-dashboard |
| waiter:no-ready-orders | Dashboard | waiter:waiter-dashboard |

## Barista

| Source | Action | Destination |
|---|---|---|
| barista:live-order-queue | Start preparing | barista:start-preparing |
| barista:live-order-queue | Mark as ready | barista:mark-as-ready |
| barista:live-order-queue | View order | barista:order-details |
| barista:live-order-queue | Empty queue demo | barista:empty-order-queue |
| barista:live-order-queue | Connection lost demo | barista:connection-lost |
| barista:order-details | Start preparing | barista:start-preparing |
| barista:order-details | Back | barista:live-order-queue |
| barista:start-preparing | Confirm | barista:updated-order-queue |
| barista:start-preparing | Cancel | barista:live-order-queue |
| barista:mark-as-ready | Confirm | barista:updated-order-queue |
| barista:mark-as-ready | Cancel | barista:live-order-queue |
| barista:updated-order-queue | Mark as ready | barista:mark-as-ready |
| barista:updated-order-queue | Back to queue | barista:live-order-queue |
| barista:updated-order-queue | Waiter handoff | waiter:ready-orders |
| barista:empty-order-queue | Return to queue | barista:live-order-queue |
| barista:connection-lost | Retry connection | barista:live-order-queue |

## Manager

| Source | Action | Destination |
|---|---|---|
| manager:manager-dashboard | Manage menu | manager:menu-management |
| manager:manager-dashboard | Review stock | manager:stock-management |
| manager:manager-dashboard | Manage add-ons | manager:addon-management |
| manager:manager-dashboard | Table QR codes | manager:qr-code-management |
| manager:menu-management | Add product | manager:add-product |
| manager:menu-management | Edit | manager:edit-product |
| manager:menu-management | Delete | manager:delete-confirmation |
| manager:menu-management | Dashboard | manager:manager-dashboard |
| manager:add-product | Save | manager:save-confirmation |
| manager:add-product | Cancel | manager:menu-management |
| manager:edit-product | Save | manager:save-confirmation |
| manager:edit-product | Cancel | manager:menu-management |
| manager:delete-confirmation | Confirm delete | manager:menu-management |
| manager:delete-confirmation | Cancel | manager:menu-management |
| manager:save-confirmation | Continue | manager:menu-management |
| manager:stock-management | Save changes | manager:save-confirmation |
| manager:stock-management | Dashboard | manager:manager-dashboard |
| manager:addon-management | Save changes | manager:save-confirmation |
| manager:addon-management | Dashboard | manager:manager-dashboard |
| manager:qr-code-management | View QR | manager:qr-code-details |
| manager:qr-code-management | Dashboard | manager:manager-dashboard |
| manager:qr-code-details | Renew QR demo | manager:qr-code-management |
| manager:qr-code-details | Back | manager:qr-code-management |

## Implementation notes
- Validate QR/table codes server-side; invalid codes must not create sessions.
- Apply deterministic allergen checks to AI recommendations; do not rely solely on generated text.
- Use server-authoritative deadlines and prevent duplicate payment/order confirmation.
- Disable or reject unauthorized and stale status updates; show failure rather than false success.
- Confirm destructive actions. Update menu and availability after successful persistence.
- Prototype transitions do not prove real data changes or cross-role synchronization.
