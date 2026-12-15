package com.smartcafe.dto.payment;

import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.enums.OrderStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

/** Digital receipt returned after an approved simulated payment. */
public record PaymentReceiptResponse(
        Integer paymentId,
        String txStatus,
        String maskedCard,
        BigDecimal amount,
        Instant paidAt,
        Integer orderId,
        String orderCode,
        OrderStatus orderStatus,
        Integer tableId,
        String tableNumber,
        String guestLabel,
        String customerNote,
        List<OrderResponse.Item> items
) {
}
