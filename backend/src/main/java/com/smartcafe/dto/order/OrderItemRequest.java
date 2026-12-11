package com.smartcafe.dto.order;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

import java.util.List;

public record OrderItemRequest(
        @NotNull Integer itemId,
        @NotNull @Min(1) @Max(20) Integer quantity,
        @Schema(description = "S / M / L. Defaults to the item's default size when omitted.")
        @Pattern(regexp = "[SMLsml]", message = "sizeCode S, M veya L olmalıdır") String sizeCode,
        List<@NotNull Integer> addOnIds,
        List<@NotBlank String> removedIngredients
) {
}
