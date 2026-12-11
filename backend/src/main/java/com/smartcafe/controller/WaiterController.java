package com.smartcafe.controller;

import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.dto.table.TableResponse;
import com.smartcafe.security.StaffUserDetailsService.StaffUserPrincipal;
import com.smartcafe.service.OrderService;
import com.smartcafe.service.TableTrackingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/waiter")
@RequiredArgsConstructor
@Tag(name = "Waiter", description = "Ready order delivery, table timeout alerts, and table vacating")
public class WaiterController {

    private final OrderService orderService;
    private final TableTrackingService tableTrackingService;

    @GetMapping("/orders/ready")
    @Operation(summary = "Teslime hazır (READY) siparişleri masa numarasına göre getir")
    public ResponseEntity<List<OrderResponse>> getReadyOrders() {
        return ResponseEntity.ok(orderService.getWaiterReadyOrders());
    }

    @PatchMapping("/orders/{id}/serve")
    @Operation(summary = "READY durumundaki siparişi SERVED yap")
    public ResponseEntity<OrderResponse> serveOrder(
            @PathVariable Integer id,
            @AuthenticationPrincipal StaffUserPrincipal principal) {
        return ResponseEntity.ok(orderService.markServed(id, principal.getUserId()));
    }

    @GetMapping("/alerts")
    @Operation(summary = "Oturum süresi dolup uyarı düşen masaları getir")
    public ResponseEntity<List<TableResponse>> getAlerts() {
        return ResponseEntity.ok(tableTrackingService.getWaiterAlertTables());
    }

    @PatchMapping("/tables/{tableId}/vacant")
    @Operation(summary = "Aktif siparişi olmayan masayı VACANT yap")
    public ResponseEntity<TableResponse> markVacant(@PathVariable Integer tableId) {
        return ResponseEntity.ok(tableTrackingService.markTableVacant(tableId));
    }
}
