package com.smartcafe.dto.order;

import com.smartcafe.enums.OrderStatus;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;

public record UpdateOrderStatusRequest(
        @Schema(description = "Target status. Barista: PREPARING or READY.", example = "PREPARING")
        @NotNull OrderStatus status
) {
}
