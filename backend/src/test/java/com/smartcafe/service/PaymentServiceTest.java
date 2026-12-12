package com.smartcafe.service;

import com.smartcafe.dto.payment.PaymentReceiptResponse;
import com.smartcafe.dto.payment.SimulatePaymentRequest;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.entity.MenuItemSize;
import com.smartcafe.entity.Order;
import com.smartcafe.entity.OrderItem;
import com.smartcafe.entity.Payment;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.exception.PaymentDeclinedException;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.OrderRepository;
import com.smartcafe.repository.PaymentRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PaymentServiceTest {

    private static final Instant NOW = Instant.parse("2026-12-11T14:00:00Z");

    @Mock
    private OrderRepository orderRepository;
    @Mock
    private PaymentRepository paymentRepository;
    @Mock
    private CafeTableRepository cafeTableRepository;

    private PaymentService paymentService;
    private CafeTable table;
    private Order order;

    @BeforeEach
    void setUp() {
        paymentService = new PaymentService(orderRepository, paymentRepository, cafeTableRepository,
                Clock.fixed(NOW, ZoneOffset.UTC));

        table = new CafeTable();
        table.setTableId(1);
        table.setTableNumber("T01");
        table.setStatus(TableStatus.OCCUPIED);
        table.setSessionExpiresAt(NOW.plusSeconds(300));
        table.setWaiterAlertSent(true);

        MenuItem latte = new MenuItem();
        latte.setItemId(2);
        latte.setName("Classic Latte");
        latte.setCategory("Hot Coffee");

        MenuItemSize medium = new MenuItemSize();
        medium.setMenuItem(latte);
        medium.setSizeCode("M");
        medium.setSizeLabel("Medium");
        latte.setSizes(java.util.List.of(medium));

        OrderItem oi = new OrderItem();
        oi.setOrderItemId(10);
        oi.setMenuItem(latte);
        oi.setQuantity(1);
        oi.setSelectedSize("M");
        oi.setUnitPrice(new BigDecimal("200.00"));

        order = new Order();
        order.setOrderId(100);
        order.setOrderCode("SC-1234");
        order.setTable(table);
        order.setGuestSessionId("guest-1");
        order.setStatus(OrderStatus.UNDER_REVIEW);
        order.setTotalAmount(new BigDecimal("200.00"));
        order.setCreatedAt(NOW.minusSeconds(60));
        order.setExpiresAt(NOW.plusSeconds(240));
        order.addItem(oi);
    }

    @Test
    void luhnCheckWorksForValidAndInvalidCards() {
        assertThat(PaymentService.isValidLuhn("4242424242424242")).isTrue();
        assertThat(PaymentService.isValidLuhn("4000000000000000")).isFalse(); // fails Luhn
        assertThat(PaymentService.isValidLuhn("4532015112830366")).isTrue();
        assertThat(PaymentService.isValidLuhn("4242424242424243")).isFalse();
    }

    @Test
    void cardEndingIn0000IsDeclinedAndKeepsOrderUnderReview() {
        // 4111111111110000 passes Luhn? Let's verify: 4111111111110000 -> wait, check a valid Luhn ending in 0000:
        // 4000000000010000: let's compute -> use 4111111111120000 or let's verify Luhn in test!
        String luhnCardEnding0000 = buildValidLuhnEndingIn0000();
        assertThat(PaymentService.isValidLuhn(luhnCardEnding0000)).isTrue();

        when(orderRepository.findByIdForUpdate(100)).thenReturn(Optional.of(order));
        when(paymentRepository.saveAndFlush(any(Payment.class))).thenAnswer(inv -> {
            Payment p = inv.getArgument(0);
            p.setPaymentId(55);
            return p;
        });

        SimulatePaymentRequest req = new SimulatePaymentRequest(
                100, "guest-1", "Test User", luhnCardEnding0000, "12/29", "123");

        assertThatThrownBy(() -> paymentService.simulatePayment(req))
                .isInstanceOf(PaymentDeclinedException.class)
                .hasMessageContaining("declined");

        assertThat(order.getStatus()).isEqualTo(OrderStatus.UNDER_REVIEW);

        ArgumentCaptor<Payment> captor = ArgumentCaptor.forClass(Payment.class);
        verify(paymentRepository).saveAndFlush(captor.capture());
        assertThat(captor.getValue().getTxStatus()).isEqualTo(Payment.DECLINED);
        assertThat(captor.getValue().getMaskedCard()).isEqualTo("**** **** **** 0000");
        assertThat(captor.getValue().getPaidAt()).isNull();
    }

    @Test
    void expiredCardIsDeclinedAndDoesNotMarkOrderPaid() {
        when(orderRepository.findByIdForUpdate(100)).thenReturn(Optional.of(order));
        when(paymentRepository.saveAndFlush(any(Payment.class))).thenAnswer(inv -> {
            Payment p = inv.getArgument(0);
            p.setPaymentId(56);
            return p;
        });

        SimulatePaymentRequest req = new SimulatePaymentRequest(
                100, "guest-1", "Test User", "4242 4242 4242 4242", "11/26", "123");

        assertThatThrownBy(() -> paymentService.simulatePayment(req))
                .isInstanceOf(PaymentDeclinedException.class);
        assertThat(order.getStatus()).isEqualTo(OrderStatus.UNDER_REVIEW);
    }

    @Test
    void validCardApprovesPaymentMarksOrderPaidAndStopsTableTimer() {
        when(orderRepository.findByIdForUpdate(100)).thenReturn(Optional.of(order));
        when(cafeTableRepository.findByIdForUpdate(1)).thenReturn(Optional.of(table));
        when(paymentRepository.saveAndFlush(any(Payment.class))).thenAnswer(inv -> {
            Payment p = inv.getArgument(0);
            p.setPaymentId(77);
            return p;
        });

        SimulatePaymentRequest req = new SimulatePaymentRequest(
                100, "guest-1", "Test User", "4242 4242 4242 4242", "12/29", "123");

        PaymentReceiptResponse receipt = paymentService.simulatePayment(req);

        assertThat(receipt.paymentId()).isEqualTo(77);
        assertThat(receipt.txStatus()).isEqualTo(Payment.APPROVED);
        assertThat(receipt.maskedCard()).isEqualTo("**** **** **** 4242");
        assertThat(receipt.orderStatus()).isEqualTo(OrderStatus.PAID);
        assertThat(receipt.paidAt()).isEqualTo(NOW);
        assertThat(receipt.items().get(0).sizeLabel()).isEqualTo("Medium");
        assertThat(order.getStatus()).isEqualTo(OrderStatus.PAID);
        assertThat(order.getPaidAt()).isEqualTo(NOW);
        assertThat(table.getSessionExpiresAt()).isNull();
        assertThat(table.isWaiterAlertSent()).isFalse();
    }

    @Test
    void expiredOrderCannotBePaid() {
        order.setExpiresAt(NOW.minusSeconds(1));
        when(orderRepository.findByIdForUpdate(100)).thenReturn(Optional.of(order));

        SimulatePaymentRequest req = new SimulatePaymentRequest(
                100, "guest-1", "Test User", "4242424242424242", "12/29", "123");

        assertThatThrownBy(() -> paymentService.simulatePayment(req))
                .isInstanceOf(ConflictException.class);
    }

    private static String buildValidLuhnEndingIn0000() {
        String prefix = "41111111111"; // 11 digits
        for (int d = 0; d <= 9; d++) {
            String candidate = prefix + d + "0000";
            if (PaymentService.isValidLuhn(candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException("No Luhn card found");
    }
}
