package com.smartcafe.dto.menu;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;

public record MenuAddOnRequest(
        @NotBlank(message = "name is required")
        @Size(max = 80, message = "name must be at most 80 characters")
        String name,
        @NotBlank(message = "addonGroup is required")
        @Size(max = 50, message = "addonGroup must be at most 50 characters")
        String addonGroup,
        @NotNull(message = "extraPrice is required")
        @DecimalMin(value = "0.00", message = "extraPrice cannot be negative")
        BigDecimal extraPrice,
        Boolean isAvailable
) {
    public boolean availableOrDefault() {
        return isAvailable == null || isAvailable;
    }
}
