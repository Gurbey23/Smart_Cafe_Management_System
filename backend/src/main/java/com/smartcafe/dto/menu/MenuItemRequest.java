package com.smartcafe.dto.menu;

import com.fasterxml.jackson.annotation.JsonInclude;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.util.List;

/**
 * Manager create / full-update payload. On PUT, sizes / addOnIds / allergens replace the current sets
 * (a {@code null} list means "leave unchanged").
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record MenuItemRequest(
        @NotBlank @Size(max = 120) String name,
        @NotBlank @Size(max = 60) String category,
        @NotNull @DecimalMin("0.00") @Digits(integer = 8, fraction = 2) BigDecimal price,
        String description,
        @Min(0) Integer calories,
        @NotBlank String ingredients,
        List<@NotBlank @Size(max = 60) String> removableIngredients,
        @Min(0) Integer stockQuantity,
        @Min(0) Integer lowStockThreshold,
        Boolean isAvailable,
        List<@jakarta.validation.Valid MenuItemSizeDto> sizes,
        List<@NotNull Integer> addOnIds,
        List<@jakarta.validation.Valid AllergenDto> allergens
) {
}
