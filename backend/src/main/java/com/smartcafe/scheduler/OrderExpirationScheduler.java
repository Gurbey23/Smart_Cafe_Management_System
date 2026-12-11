package com.smartcafe.scheduler;

import com.smartcafe.enums.OrderStatus;
import com.smartcafe.repository.OrderRepository;
import com.smartcafe.service.OrderService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Instant;
import java.util.List;

@Slf4j
@Component
@RequiredArgsConstructor
public class OrderExpirationScheduler {

    private final OrderRepository orderRepository;
    private final OrderService orderService;
    private final Clock clock;

    @Scheduled(
            fixedDelayString = "${app.scheduler.order-expiration-ms:30000}",
            initialDelayString = "${app.scheduler.initial-delay-ms:10000}"
    )
    public int expireOverdueOrders() {
        Instant now = clock.instant();
        List<Integer> overdueIds = orderRepository.findIdsByStatusAndExpiresAtBefore(OrderStatus.UNDER_REVIEW, now);
        int expiredCount = 0;
        for (Integer orderId : overdueIds) {
            try {
                if (orderService.expireOrder(orderId, now)) {
                    expiredCount++;
                }
            } catch (Exception ex) {
                log.error("Sipariş süre aşımı işlenemedi: orderId={}", orderId, ex);
            }
        }
        if (expiredCount > 0) {
            log.info("{} adet süresi dolmuş sipariş EXPIRED yapıldı ve stoklar iade edildi.", expiredCount);
        }
        return expiredCount;
    }
}
