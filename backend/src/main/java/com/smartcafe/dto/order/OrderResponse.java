package com.smartcafe.dto.order;

import com.smartcafe.entity.MenuItemSize;
import com.smartcafe.entity.Order;
import com.smartcafe.entity.OrderItem;
import com.smartcafe.enums.OrderStatus;

import java.math.BigDecimal;
import java.time.Duration;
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
        Long remainingSeconds,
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
            String sizeLabel,
            BigDecimal unitPrice,
            BigDecimal lineTotal,
            List<String> selectedAddOns,
            List<String> removedIngredients
    ) {
        public static Item from(OrderItem oi) {
            String sizeLabel = null;
            if (oi.getSelectedSize() != null && oi.getMenuItem().getSizes() != null) {
                sizeLabel = oi.getMenuItem().getSizes().stream()
                        .filter(s -> s.getSizeCode().equalsIgnoreCase(oi.getSelectedSize()))
                        .map(MenuItemSize::getSizeLabel)
                        .findFirst()
                        .orElse(null);
            }
            return new Item(
                    oi.getOrderItemId(),
                    oi.getMenuItem().getItemId(),
                    oi.getMenuItem().getName(),
                    oi.getMenuItem().getCategory(),
                    oi.getQuantity(),
                    oi.getSelectedSize(),
                    sizeLabel,
                    oi.getUnitPrice(),
                    oi.getLineTotal(),
                    List.copyOf(oi.getSelectedAddOns()),
                    List.copyOf(oi.getRemovedIngredients()));
        }
    }

    public static OrderResponse from(Order o, Instant now) {
        long remainingSeconds = (o.getStatus() == OrderStatus.UNDER_REVIEW && o.getExpiresAt() != null)
                ? Math.max(0L, Duration.between(now, o.getExpiresAt()).getSeconds())
                : 0L;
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
                remainingSeconds,
                o.getPaidAt(),
                o.getPreparingAt(),
                o.getReadyAt(),
                o.getServedAt(),
                o.getItems().stream().map(Item::from).toList());
    }
}
