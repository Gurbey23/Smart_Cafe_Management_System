package com.smartcafe.service;

import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.dto.payment.PaymentReceiptResponse;
import com.smartcafe.dto.payment.SimulatePaymentRequest;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.entity.Order;
import com.smartcafe.entity.Payment;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.exception.PaymentDeclinedException;
import com.smartcafe.exception.ResourceNotFoundException;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.OrderRepository;
import com.smartcafe.repository.PaymentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;
import java.time.YearMonth;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
@RequiredArgsConstructor
public class PaymentService {

    private static final Pattern SIXTEEN_DIGITS = Pattern.compile("^\\d{16}$");
    private static final Pattern EXPIRY_PATTERN = Pattern.compile("^(0[1-9]|1[0-2])/(\\d{2})$");
    private static final Pattern CVV_PATTERN = Pattern.compile("^\\d{3}$");

    private final OrderRepository orderRepository;
    private final PaymentRepository paymentRepository;
    private final CafeTableRepository cafeTableRepository;
    private final Clock clock;

    @Transactional(noRollbackFor = PaymentDeclinedException.class)
    public PaymentReceiptResponse simulatePayment(SimulatePaymentRequest request) {
        Order order = orderRepository.findByIdForUpdate(request.orderId())
                .orElseThrow(() -> new ResourceNotFoundException("Order not found: " + request.orderId()));

        if (!order.getGuestSessionId().equals(request.guestSessionId().trim())) {
            throw new AccessDeniedException("You do not have permission to pay for this order.");
        }

        Instant now = clock.instant();
        if (order.getStatus() != OrderStatus.UNDER_REVIEW) {
            throw new ConflictException("Only UNDER_REVIEW orders can be paid. Current status: "
                    + order.getStatus());
        }
        if (order.getExpiresAt().isBefore(now)) {
            throw new ConflictException("Order payment window has expired.");
        }
        if (order.getTable().getSessionExpiresAt() != null && !order.getTable().getSessionExpiresAt().isAfter(now)) {
            throw new ConflictException("Table session has expired. Please start a new session.");
        }

        String digits = request.cardNumber().replaceAll("[\\s-]+", "");
        String maskedCard = maskCard(digits);

        String declineReason = validateCard(digits, request.expiry().trim(), request.cvv().trim());
        if (declineReason != null) {
            Payment declined = new Payment();
            declined.setOrder(order);
            declined.setMaskedCard(maskedCard);
            declined.setAmount(order.getTotalAmount());
            declined.setTxStatus(Payment.DECLINED);
            declined.setPaidAt(null);
            declined = paymentRepository.saveAndFlush(declined);
            throw new PaymentDeclinedException(order.getOrderId(), declined.getPaymentId(), maskedCard, declineReason);
        }

        // 1. Insert APPROVED payment (uq_payment_one_approved guards against concurrent double charge)
        Payment payment = new Payment();
        payment.setOrder(order);
        payment.setMaskedCard(maskedCard);
        payment.setAmount(order.getTotalAmount());
        payment.setTxStatus(Payment.APPROVED);
        payment.setPaidAt(now);
        payment = paymentRepository.saveAndFlush(payment);

        // 2. Mark order PAID
        order.setStatus(OrderStatus.PAID);
        order.setPaidAt(now);

        // 3. Stop shared table session timer and clear any pending waiter timeout alert
        CafeTable table = cafeTableRepository.findByIdForUpdate(order.getTable().getTableId())
                .orElseThrow(() -> new ResourceNotFoundException("Table not found."));
        table.setSessionExpiresAt(null);
        table.setWaiterAlertSent(false);
        table.setUpdatedAt(now);

        List<OrderResponse.Item> items = order.getItems().stream()
                .map(OrderResponse.Item::from)
                .toList();

        return new PaymentReceiptResponse(
                payment.getPaymentId(),
                payment.getTxStatus(),
                payment.getMaskedCard(),
                payment.getAmount(),
                payment.getPaidAt(),
                order.getOrderId(),
                order.getOrderCode(),
                order.getStatus(),
                table.getTableId(),
                table.getTableNumber(),
                order.getGuestLabel(),
                order.getCustomerNote(),
                items);
    }

    private String validateCard(String digits, String expiry, String cvv) {
        if (!SIXTEEN_DIGITS.matcher(digits).matches()) {
            return "Card number must be 16 digits.";
        }
        if (!isValidLuhn(digits)) {
            return "Invalid card number (Luhn check failed).";
        }
        Matcher expiryMatcher = EXPIRY_PATTERN.matcher(expiry);
        if (!expiryMatcher.matches()) {
            return "Expiration date must be in MM/YY format.";
        }
        int month = Integer.parseInt(expiryMatcher.group(1));
        int year = 2000 + Integer.parseInt(expiryMatcher.group(2));
        YearMonth cardYm = YearMonth.of(year, month);
        YearMonth currentYm = YearMonth.now(clock.withZone(java.time.ZoneOffset.UTC));
        if (cardYm.isBefore(currentYm)) {
            return "Card has expired.";
        }
        if (!CVV_PATTERN.matcher(cvv).matches()) {
            return "CVV must be 3 digits.";
        }
        if (digits.endsWith("0000")) {
            return "Card was declined by the issuing bank.";
        }
        return null;
    }

    public static boolean isValidLuhn(String digits) {
        if (digits == null || digits.isEmpty()) {
            return false;
        }
        int sum = 0;
        boolean doubleDigit = false;
        for (int i = digits.length() - 1; i >= 0; i--) {
            char c = digits.charAt(i);
            if (c < '0' || c > '9') {
                return false;
            }
            int d = c - '0';
            if (doubleDigit) {
                d *= 2;
                if (d > 9) {
                    d -= 9;
                }
            }
            sum += d;
            doubleDigit = !doubleDigit;
        }
        return sum % 10 == 0;
    }

    private static String maskCard(String digits) {
        if (digits.length() >= 4) {
            return "**** **** **** " + digits.substring(digits.length() - 4);
        }
        return "**** **** **** ****";
    }
}
