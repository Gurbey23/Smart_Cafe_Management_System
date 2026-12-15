package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.dto.admin.DailySummaryResponse;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.MenuItemRepository;
import com.smartcafe.repository.OrderRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AdminSummaryService {

    private static final List<OrderStatus> REVENUE_STATUSES = List.of(
            OrderStatus.PAID,
            OrderStatus.PREPARING,
            OrderStatus.READY,
            OrderStatus.SERVED);

    private final OrderRepository orderRepository;
    private final CafeTableRepository cafeTableRepository;
    private final MenuItemRepository menuItemRepository;
    private final AppProperties props;
    private final Clock clock;

    @Transactional(readOnly = true)
    public DailySummaryResponse getDailySummary() {
        String tzId = props.businessTimezone() != null ? props.businessTimezone() : "Europe/Istanbul";
        ZoneId zone = ZoneId.of(tzId);
        LocalDate today = LocalDate.now(clock.withZone(zone));
        Instant start = today.atStartOfDay(zone).toInstant();
        Instant end = today.plusDays(1).atStartOfDay(zone).toInstant();

        long totalOrders = orderRepository.countPaidBetween(REVENUE_STATUSES, start, end);
        BigDecimal totalRevenue = orderRepository.sumRevenueBetween(REVENUE_STATUSES, start, end);

        Map<OrderStatus, Long> byStatus = new EnumMap<>(OrderStatus.class);
        for (OrderStatus status : REVENUE_STATUSES) {
            byStatus.put(status, 0L);
        }
        for (Object[] row : orderRepository.countByStatusPaidBetween(REVENUE_STATUSES, start, end)) {
            byStatus.put((OrderStatus) row[0], ((Number) row[1]).longValue());
        }

        long occupiedTables = cafeTableRepository.countByStatus(TableStatus.OCCUPIED);
        long totalTables = cafeTableRepository.count();

        List<DailySummaryResponse.LowStockItem> lowStockItems = menuItemRepository.findLowStockItems().stream()
                .map(m -> new DailySummaryResponse.LowStockItem(
                        m.getItemId(),
                        m.getName(),
                        m.getCategory(),
                        m.getStockQuantity(),
                        m.getLowStockThreshold(),
                        m.isAvailable()))
                .toList();

        return new DailySummaryResponse(
                today,
                zone.getId(),
                start,
                end,
                totalOrders,
                byStatus,
                totalRevenue,
                occupiedTables,
                totalTables,
                lowStockItems);
    }
}
