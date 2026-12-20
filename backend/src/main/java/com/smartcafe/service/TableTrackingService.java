package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.dto.table.TableEnterRequest;
import com.smartcafe.dto.table.TableResponse;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.exception.BadRequestException;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.exception.ResourceNotFoundException;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.OrderRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class TableTrackingService {

    private static final List<OrderStatus> ACTIVE_ORDER_STATUSES = List.of(
            OrderStatus.UNDER_REVIEW,
            OrderStatus.PAID,
            OrderStatus.PREPARING,
            OrderStatus.READY);

    private final CafeTableRepository cafeTableRepository;
    private final OrderRepository orderRepository;
    private final AppProperties props;
    private final Clock clock;
    private final SecureRandom secureRandom = new SecureRandom();

    @Transactional
    public TableResponse enterTable(TableEnterRequest request) {
        boolean hasQr = StringUtils.hasText(request.qrToken());
        boolean hasCode = StringUtils.hasText(request.fallbackCode());
        if (!hasQr && !hasCode) {
            throw new BadRequestException("Either qrToken or 4-digit fallbackCode is required.");
        }

        CafeTable lookup = hasQr
                ? cafeTableRepository.findByQrToken(request.qrToken().trim()).orElse(null)
                : cafeTableRepository.findByFallbackCode(request.fallbackCode().trim()).orElse(null);

        if (lookup == null || !lookup.isActive()) {
            throw new ResourceNotFoundException("Table not found or inactive.");
        }

        CafeTable table = cafeTableRepository.findByIdForUpdate(lookup.getTableId())
                .orElseThrow(() -> new ResourceNotFoundException("Table not found."));
        if (!table.isActive()) {
            throw new ResourceNotFoundException("Table not found or inactive.");
        }

        Instant now = clock.instant();
        String guestSessionId = StringUtils.hasText(request.guestSessionId())
                ? request.guestSessionId().trim()
                : UUID.randomUUID().toString();

        if (table.getStatus() == TableStatus.VACANT) {
            table.setStatus(TableStatus.OCCUPIED);
            table.setSessionExpiresAt(now.plus(props.table().sessionMinutes(), ChronoUnit.MINUTES));
            table.setSessionExtended(false);
            table.setWaiterAlertSent(false);
            table.setUpdatedAt(now);
        } else if (table.getStatus() == TableStatus.OCCUPIED) {
            // Multi-guest support: attach to existing session, NEVER reset timer or waiterAlertSent.
        } else {
            throw new ConflictException("This table is currently reserved.");
        }

        int activeOrders = countActiveOrders(table.getTableId());
        return TableResponse.guestView(table, now, guestSessionId, activeOrders);
    }

    @Transactional
    public TableResponse extendSession(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + tableId));

        if (table.getStatus() != TableStatus.OCCUPIED || table.getSessionExpiresAt() == null) {
            throw new ConflictException("No active table session to extend.");
        }
        if (table.isSessionExtended()) {
            throw new ConflictException("Table session can only be extended once.");
        }

        Instant now = clock.instant();
        Instant base = table.getSessionExpiresAt().isBefore(now) ? now : table.getSessionExpiresAt();
        table.setSessionExpiresAt(base.plus(props.table().extensionMinutes(), ChronoUnit.MINUTES));
        table.setSessionExtended(true);
        table.setUpdatedAt(now);

        return TableResponse.publicView(table, now, countActiveOrders(tableId));
    }

    @Transactional
    public TableResponse markTableVacant(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + tableId));

        if (orderRepository.existsByTableTableIdAndStatusIn(tableId, ACTIVE_ORDER_STATUSES)) {
            throw new ConflictException("Cannot mark table vacant while active or unpaid orders exist.");
        }

        Instant now = clock.instant();
        table.setStatus(TableStatus.VACANT);
        table.setSessionExpiresAt(null);
        table.setSessionExtended(false);
        table.setWaiterAlertSent(false);
        table.setUpdatedAt(now);

        return TableResponse.publicView(table, now, 0);
    }

    @Transactional
    public TableResponse rotateQr(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + tableId));

        String newCode;
        String newToken;
        do {
            newCode = String.format("%04d", secureRandom.nextInt(10000));
            newToken = "QR_" + table.getTableNumber() + "_" + newCode;
        } while (newCode.equals(table.getFallbackCode())
                || cafeTableRepository.existsByFallbackCode(newCode)
                || cafeTableRepository.existsByQrToken(newToken));

        Instant now = clock.instant();
        table.setFallbackCode(newCode);
        table.setQrToken(newToken);
        table.setQrRotatedAt(now);
        table.setUpdatedAt(now);

        return TableResponse.adminView(table, now, countActiveOrders(tableId));
    }

    @Transactional
    public TableResponse updateTableStatus(Integer tableId, TableStatus newStatus) {
        return updateTableStatus(tableId, newStatus, false);
    }

    @Transactional
    public TableResponse updateTableStatus(Integer tableId, TableStatus newStatus, boolean force) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + tableId));

        Instant now = clock.instant();
        if (newStatus == TableStatus.VACANT) {
            if (!force && orderRepository.existsByTableTableIdAndStatusIn(tableId, ACTIVE_ORDER_STATUSES)) {
                throw new ConflictException("Cannot mark table vacant while active or unpaid orders exist.");
            }
            table.setStatus(TableStatus.VACANT);
            table.setSessionExpiresAt(null);
            table.setSessionExtended(false);
            table.setWaiterAlertSent(false);
        } else if (newStatus == TableStatus.RESERVED) {
            if (!force && orderRepository.existsByTableTableIdAndStatusIn(tableId, ACTIVE_ORDER_STATUSES)) {
                throw new ConflictException("Cannot mark table reserved while active or unpaid orders exist.");
            }
            table.setStatus(TableStatus.RESERVED);
            table.setSessionExpiresAt(null);
            table.setSessionExtended(false);
            table.setWaiterAlertSent(false);
        } else {
            if (table.getStatus() != TableStatus.OCCUPIED || table.getSessionExpiresAt() == null) {
                table.setSessionExpiresAt(now.plus(props.table().sessionMinutes(), ChronoUnit.MINUTES));
                table.setSessionExtended(false);
                table.setWaiterAlertSent(false);
            }
            table.setStatus(TableStatus.OCCUPIED);
        }
        table.setUpdatedAt(now);

        return TableResponse.adminView(table, now, countActiveOrders(tableId));
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getPublicTableMap() {
        Instant now = clock.instant();
        Map<Integer, Integer> activeCounts = loadActiveOrderCountsByTableId();
        return cafeTableRepository.findByActiveTrueOrderByTableNumberAsc().stream()
                .map(t -> TableResponse.publicView(t, now, activeCounts.getOrDefault(t.getTableId(), 0)))
                .toList();
    }

    @Transactional(readOnly = true)
    public TableResponse getTableById(Integer tableId) {
        CafeTable table = cafeTableRepository.findById(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + tableId));
        return TableResponse.publicView(table, clock.instant(), countActiveOrders(tableId));
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getAdminTables() {
        Instant now = clock.instant();
        Map<Integer, Integer> activeCounts = loadActiveOrderCountsByTableId();
        return cafeTableRepository.findAllByOrderByTableNumberAsc().stream()
                .map(t -> TableResponse.adminView(t, now, activeCounts.getOrDefault(t.getTableId(), 0)))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getWaiterAlertTables() {
        Instant now = clock.instant();
        Map<Integer, Integer> activeCounts = loadActiveOrderCountsByTableId();
        return cafeTableRepository.findByStatusAndWaiterAlertSentTrueOrderByTableNumberAsc(TableStatus.OCCUPIED)
                .stream()
                .map(t -> TableResponse.publicView(t, now, activeCounts.getOrDefault(t.getTableId(), 0)))
                .toList();
    }

    private int countActiveOrders(Integer tableId) {
        return orderRepository.countByTableTableIdAndStatusIn(tableId, ACTIVE_ORDER_STATUSES);
    }

    private Map<Integer, Integer> loadActiveOrderCountsByTableId() {
        Map<Integer, Integer> counts = new HashMap<>();
        for (Object[] row : orderRepository.countActiveOrdersGroupedByTable(ACTIVE_ORDER_STATUSES)) {
            Integer tableId = (Integer) row[0];
            int count = ((Number) row[1]).intValue();
            counts.put(tableId, count);
        }
        return counts;
    }
}
