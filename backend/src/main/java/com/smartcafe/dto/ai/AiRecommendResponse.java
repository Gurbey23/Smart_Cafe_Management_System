package com.smartcafe.dto.ai;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

public record AiRecommendResponse(
        Integer logId,
        String reply,
        List<Integer> recommendedItemIds,
        List<RecommendedItem> recommendedItems,
        List<String> selectedAllergens,
        boolean allergenChecked,
        String provider,
        Instant createdAt
) {
    public record RecommendedItem(
            Integer itemId,
            String name,
            String category,
            BigDecimal price,
            Integer calories,
            String imageUrl
    ) {
    }
}
