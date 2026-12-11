package com.smartcafe.dto.order;

import com.smartcafe.entity.Order;
import com.smartcafe.entity.OrderItem;
import com.smartcafe.enums.OrderStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

public record OrderResponse(
        Integer orderId,
        String orderCode,
        Integer tableId,
        String tableNumber,
        String guestSessionId,
        String guestLabel,
        String orderType,
        OrderStatus status,
        BigDecimal totalAmount,
        String customerNote,
        Integer handledByUserId,
        String handledByName,
        Instant createdAt,
        Instant expiresAt,
        Instant paidAt,
        Instant preparingAt,
        Instant readyAt,
        Instant servedAt,
        List<Item> items
) {

    public record Item(
            Integer orderItemId,
            Integer itemId,
            String itemName,
            String category,
            Integer quantity,
            String selectedSize,
            BigDecimal unitPrice,
            BigDecimal lineTotal,
            List<String> selectedAddOns,
            List<String> removedIngredients
    ) {
        public static Item from(OrderItem oi) {
            return new Item(oi.getOrderItemId(), oi.getMenuItem().getItemId(), oi.getMenuItem().getName(),
                    oi.getMenuItem().getCategory(), oi.getQuantity(), oi.getSelectedSize(), oi.getUnitPrice(),
                    oi.getLineTotal(), List.copyOf(oi.getSelectedAddOns()), List.copyOf(oi.getRemovedIngredients()));
        }
    }

    public static OrderResponse from(Order o) {
        return new OrderResponse(
                o.getOrderId(),
                o.getOrderCode(),
                o.getTable().getTableId(),
                o.getTable().getTableNumber(),
                o.getGuestSessionId(),
                o.getGuestLabel(),
                o.getOrderType(),
                o.getStatus(),
                o.getTotalAmount(),
                o.getCustomerNote(),
                o.getHandledBy() == null ? null : o.getHandledBy().getUserId(),
                o.getHandledBy() == null ? null : o.getHandledBy().getFullName(),
                o.getCreatedAt(),
                o.getExpiresAt(),
                o.getPaidAt(),
                o.getPreparingAt(),
                o.getReadyAt(),
                o.getServedAt(),
                o.getItems().stream().map(Item::from).toList());
    }
}
