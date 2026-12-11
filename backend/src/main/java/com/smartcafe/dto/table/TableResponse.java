package com.smartcafe.dto.table;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.enums.TableStatus;

import java.time.Duration;
import java.time.Instant;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record TableResponse(
        Integer tableId,
        String tableNumber,
        Integer capacity,
        String zone,
        TableStatus status,
        Boolean active,
        Instant sessionExpiresAt,
        Long remainingSeconds,
        Boolean sessionExtended,
        Boolean waiterAlertSent,
        Instant updatedAt,
        /* only set for the guest who entered the table */
        String guestSessionId,
        /* only exposed to managers */
        String qrToken,
        String fallbackCode,
        Instant qrRotatedAt
) {

    public static TableResponse publicView(CafeTable t, Instant now) {
        return of(t, now, null, false);
    }

    public static TableResponse guestView(CafeTable t, Instant now, String guestSessionId) {
        return of(t, now, guestSessionId, false);
    }

    public static TableResponse adminView(CafeTable t, Instant now) {
        return of(t, now, null, true);
    }

    private static TableResponse of(CafeTable t, Instant now, String guestSessionId, boolean admin) {
        Long remaining = t.getSessionExpiresAt() == null ? null
                : Math.max(0L, Duration.between(now, t.getSessionExpiresAt()).getSeconds());
        return new TableResponse(
                t.getTableId(),
                t.getTableNumber(),
                t.getCapacity(),
                t.getZone(),
                t.getStatus(),
                t.isActive(),
                t.getSessionExpiresAt(),
                remaining,
                t.isSessionExtended(),
                t.isWaiterAlertSent(),
                t.getUpdatedAt(),
                guestSessionId,
                admin ? t.getQrToken() : null,
                admin ? t.getFallbackCode() : null,
                admin ? t.getQrRotatedAt() : null);
    }
}
