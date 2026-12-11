package com.smartcafe.controller;

import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.dto.order.UpdateOrderStatusRequest;
import com.smartcafe.security.StaffUserDetailsService.StaffUserPrincipal;
import com.smartcafe.service.OrderService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/barista")
@RequiredArgsConstructor
@Tag(name = "Barista", description = "Barista kitchen queue and preparation workflow")
public class BaristaController {

    private final OrderService orderService;

    @GetMapping("/orders")
    @Operation(summary = "PAID ve PREPARING siparişleri FIFO sırasıyla listele")
    public ResponseEntity<List<OrderResponse>> getQueue() {
        return ResponseEntity.ok(orderService.getBaristaQueue());
    }

    @PatchMapping("/orders/{id}/status")
    @Operation(summary = "Sipariş durumunu PAID -> PREPARING veya PREPARING -> READY olarak güncelle")
    public ResponseEntity<OrderResponse> updateStatus(
            @PathVariable Integer id,
            @Valid @RequestBody UpdateOrderStatusRequest request,
            @AuthenticationPrincipal StaffUserPrincipal principal) {
        return ResponseEntity.ok(orderService.updateBaristaStatus(id, request.status(), principal.getUserId()));
    }
}
