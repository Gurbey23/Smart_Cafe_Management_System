package com.smartcafe.controller;

import com.smartcafe.dto.payment.PaymentReceiptResponse;
import com.smartcafe.dto.payment.SimulatePaymentRequest;
import com.smartcafe.service.PaymentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/payments")
@RequiredArgsConstructor
@Tag(name = "Payments (Guest)", description = "Simulated card validation and receipt generation")
public class PaymentController {

    private final PaymentService paymentService;

    @PostMapping("/simulate")
    @Operation(summary = "Simulate card payment (Luhn, MM/YY, CVV; cards ending in 0000 return 402)")
    public ResponseEntity<PaymentReceiptResponse> simulatePayment(@Valid @RequestBody SimulatePaymentRequest request) {
        return ResponseEntity.ok(paymentService.simulatePayment(request));
    }
}
