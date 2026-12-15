package com.smartcafe.dto.admin;

import com.smartcafe.enums.OrderStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

public record DailySummaryResponse(
        LocalDate date,
        String timezone,
        Instant periodStart,
        Instant periodEnd,
        long totalOrders,
        Map<OrderStatus, Long> ordersByStatus,
        BigDecimal totalRevenue,
        long occupiedTables,
        long totalTables,
        List<LowStockItem> lowStockItems
) {
    public record LowStockItem(
            Integer itemId,
            String name,
            String category,
            Integer stockQuantity,
            Integer lowStockThreshold,
            boolean isAvailable
    ) {
    }
}
