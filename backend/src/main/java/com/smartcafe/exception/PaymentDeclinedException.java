package com.smartcafe.exception;

import lombok.Getter;

/**
 * Simulated card decline (HTTP 402). Thrown <b>after</b> the DECLINED payment row was written; the payment
 * transaction is configured with {@code noRollbackFor = PaymentDeclinedException.class} so the row is kept.
 */
@Getter
public class PaymentDeclinedException extends RuntimeException {

    private final Integer orderId;
    private final Integer paymentId;
    private final String maskedCard;
    private final String reason;

    public PaymentDeclinedException(Integer orderId, Integer paymentId, String maskedCard, String reason) {
        super("Ödeme reddedildi: " + reason);
        this.orderId = orderId;
        this.paymentId = paymentId;
        this.maskedCard = maskedCard;
        this.reason = reason;
    }
}
