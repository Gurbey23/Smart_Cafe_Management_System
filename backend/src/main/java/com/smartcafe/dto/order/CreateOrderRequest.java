package com.smartcafe.dto.order;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

public record CreateOrderRequest(
        @NotNull Integer tableId,
        @NotBlank @Size(max = 64) String guestSessionId,
        @Size(max = 40) String guestLabel,
        @Size(max = 200, message = "customerNote must be at most 200 characters") String customerNote,
        @NotEmpty(message = "Order must contain at least 1 item") @Size(max = 30) List<@NotNull @Valid OrderItemRequest> items
) {
}
