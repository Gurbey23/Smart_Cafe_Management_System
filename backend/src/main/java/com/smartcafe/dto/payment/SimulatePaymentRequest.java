package com.smartcafe.dto.payment;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/**
 * Simulated card payment. Format problems (bad Luhn, past expiry, wrong CVV) are reported as a declined
 * transaction (402) and recorded in {@code payment}, so the guest can retry with another card.
 */
public record SimulatePaymentRequest(
        @NotNull Integer orderId,
        @NotBlank @Size(max = 64) String guestSessionId,
        @Size(max = 80) String cardHolderName,
        @Schema(example = "4242 4242 4242 4242") @NotBlank @Size(max = 32) String cardNumber,
        @Schema(example = "12/29", description = "MM/YY") @NotBlank @Size(max = 7) String expiry,
        @Schema(example = "123") @NotBlank @Size(max = 4) String cvv
) {
    @Override
    public String toString() {
        // Never log card data.
        return "SimulatePaymentRequest[orderId=" + orderId + ", guestSessionId=" + guestSessionId + "]";
    }
}
