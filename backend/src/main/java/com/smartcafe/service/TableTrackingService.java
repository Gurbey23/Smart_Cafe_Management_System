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
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class TableTrackingService {

    private static final List<OrderStatus> BLOCKING_ORDER_STATUSES = List.of(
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
            throw new BadRequestException("qrToken veya 4 haneli fallbackCode zorunludur.");
        }

        CafeTable lookup = hasQr
                ? cafeTableRepository.findByQrToken(request.qrToken().trim()).orElse(null)
                : cafeTableRepository.findByFallbackCode(request.fallbackCode().trim()).orElse(null);

        if (lookup == null || !lookup.isActive()) {
            throw new ResourceNotFoundException("Masa bulunamadı veya aktif değil.");
        }

        CafeTable table = cafeTableRepository.findByIdForUpdate(lookup.getTableId())
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı."));
        if (!table.isActive()) {
            throw new ResourceNotFoundException("Masa bulunamadı veya aktif değil.");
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
            throw new ConflictException("Bu masa şu anda rezerve edilmiş durumda.");
        }

        return TableResponse.guestView(table, now, guestSessionId);
    }

    @Transactional
    public TableResponse extendSession(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı: " + tableId));

        if (table.getStatus() != TableStatus.OCCUPIED || table.getSessionExpiresAt() == null) {
            throw new ConflictException("Uzatılacak aktif bir masa oturumu yok.");
        }
        if (table.isSessionExtended()) {
            throw new ConflictException("Masa oturum süresi en fazla 1 kez uzatılabilir.");
        }

        Instant now = clock.instant();
        Instant base = table.getSessionExpiresAt().isBefore(now) ? now : table.getSessionExpiresAt();
        table.setSessionExpiresAt(base.plus(props.table().extensionMinutes(), ChronoUnit.MINUTES));
        table.setSessionExtended(true);
        table.setUpdatedAt(now);

        return TableResponse.publicView(table, now);
    }

    @Transactional
    public TableResponse markTableVacant(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı: " + tableId));

        if (orderRepository.existsByTableTableIdAndStatusIn(tableId, BLOCKING_ORDER_STATUSES)) {
            throw new ConflictException("Masada aktif veya ödeme bekleyen sipariş varken masa boşaltılamaz.");
        }

        Instant now = clock.instant();
        table.setStatus(TableStatus.VACANT);
        table.setSessionExpiresAt(null);
        table.setSessionExtended(false);
        table.setWaiterAlertSent(false);
        table.setUpdatedAt(now);

        return TableResponse.publicView(table, now);
    }

    @Transactional
    public TableResponse rotateQr(Integer tableId) {
        CafeTable table = cafeTableRepository.findByIdForUpdate(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı: " + tableId));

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

        return TableResponse.adminView(table, now);
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getPublicTableMap() {
        Instant now = clock.instant();
        return cafeTableRepository.findByActiveTrueOrderByTableNumberAsc().stream()
                .map(t -> TableResponse.publicView(t, now))
                .toList();
    }

    @Transactional(readOnly = true)
    public TableResponse getTableById(Integer tableId) {
        CafeTable table = cafeTableRepository.findById(tableId)
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı: " + tableId));
        return TableResponse.publicView(table, clock.instant());
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getAdminTables() {
        Instant now = clock.instant();
        return cafeTableRepository.findAllByOrderByTableNumberAsc().stream()
                .map(t -> TableResponse.adminView(t, now))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<TableResponse> getWaiterAlertTables() {
        Instant now = clock.instant();
        return cafeTableRepository.findByStatusAndWaiterAlertSentTrueOrderByTableNumberAsc(TableStatus.OCCUPIED)
                .stream()
                .map(t -> TableResponse.publicView(t, now))
                .toList();
    }
}
