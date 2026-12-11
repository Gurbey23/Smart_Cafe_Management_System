package com.smartcafe.dto.menu;

import java.math.BigDecimal;
import java.util.List;

public record MenuItemResponse(
        Integer itemId,
        String name,
        String category,
        BigDecimal price,
        String description,
        Integer calories,
        String ingredients,
        List<String> removableIngredients,
        Integer stockQuantity,
        Integer lowStockThreshold,
        boolean lowStock,
        boolean isAvailable,
        String imageUrl,
        List<MenuItemSizeDto> sizes,
        List<MenuAddOnDto> addOns,
        List<AllergenDto> allergens
) {
}
