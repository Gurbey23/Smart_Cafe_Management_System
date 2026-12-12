package com.smartcafe.controller;

import com.smartcafe.dto.order.CreateOrderRequest;
import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.security.StaffUserDetailsService.StaffUserPrincipal;
import com.smartcafe.service.OrderService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/orders")
@RequiredArgsConstructor
@Tag(name = "Orders (Guest)", description = "Guest order creation, tracking, and cancellation")
public class OrderController {

    private final OrderService orderService;

    @PostMapping
    @Operation(summary = "Create a new order (UNDER_REVIEW, atomic stock decrement, server-side pricing)")
    public ResponseEntity<OrderResponse> createOrder(@Valid @RequestBody CreateOrderRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(orderService.createOrder(request));
    }

    @GetMapping("/{orderId}")
    @Operation(summary = "Get order details (requires matching guestSessionId or authenticated staff JWT)")
    public ResponseEntity<OrderResponse> getOrder(
            @PathVariable Integer orderId,
            @RequestParam(required = false) String guestSessionId,
            @AuthenticationPrincipal StaffUserPrincipal principal) {
        boolean isStaff = principal != null;
        return ResponseEntity.ok(orderService.getOrder(orderId, guestSessionId, isStaff));
    }

    @GetMapping
    @Operation(summary = "List orders for a guest session, optionally filtered by tableId")
    public ResponseEntity<List<OrderResponse>> getGuestOrders(
            @RequestParam String guestSessionId,
            @RequestParam(required = false) Integer tableId) {
        return ResponseEntity.ok(orderService.getGuestOrders(guestSessionId, tableId));
    }

    @PostMapping("/{orderId}/cancel")
    @Operation(summary = "Cancel an UNDER_REVIEW order and restore stock")
    public ResponseEntity<OrderResponse> cancelOrder(
            @PathVariable Integer orderId,
            @RequestParam(required = false) String guestSessionId,
            @RequestBody(required = false) Map<String, String> body) {
        String effectiveSessionId = StringUtils.hasText(guestSessionId)
                ? guestSessionId
                : (body == null ? null : body.get("guestSessionId"));
        return ResponseEntity.ok(orderService.cancelOrder(orderId, effectiveSessionId));
    }
}
