package com.smartcafe.scheduler;

import com.smartcafe.entity.CafeTable;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.repository.CafeTableRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;
import java.util.List;

@Slf4j
@Component
@RequiredArgsConstructor
public class TableSessionAlertScheduler {

    private final CafeTableRepository cafeTableRepository;
    private final Clock clock;

    @Scheduled(
            fixedDelayString = "${app.scheduler.table-alert-ms:30000}",
            initialDelayString = "${app.scheduler.initial-delay-ms:10000}"
    )
    @Transactional
    public int flagExpiredTableSessions() {
        Instant now = clock.instant();
        List<CafeTable> expiredTables = cafeTableRepository.findExpiredSessionsWithoutAlertForUpdate(
                TableStatus.OCCUPIED, now);
        for (CafeTable table : expiredTables) {
            table.setWaiterAlertSent(true);
            table.setUpdatedAt(now);
        }
        if (!expiredTables.isEmpty()) {
            log.info("{} adet masa için garson süre uyarısı (waiter_alert_sent=true) oluşturuldu.",
                    expiredTables.size());
        }
        return expiredTables.size();
    }
}
