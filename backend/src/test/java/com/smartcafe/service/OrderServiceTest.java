package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.dto.order.CreateOrderRequest;
import com.smartcafe.dto.order.OrderItemRequest;
import com.smartcafe.dto.order.OrderResponse;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.entity.MenuAddOn;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.entity.MenuItemSize;
import com.smartcafe.entity.Order;
import com.smartcafe.entity.OrderItem;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.exception.BadRequestException;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.MenuItemRepository;
import com.smartcafe.repository.OrderRepository;
import com.smartcafe.repository.StaffUserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OrderServiceTest {

    private static final Instant NOW = Instant.parse("2026-12-11T14:00:00Z");

    @Mock
    private OrderRepository orderRepository;
    @Mock
    private CafeTableRepository cafeTableRepository;
    @Mock
    private MenuItemRepository menuItemRepository;
    @Mock
    private StaffUserRepository staffUserRepository;

    private OrderService orderService;
    private CafeTable table;
    private MenuItem latte;

    @BeforeEach
    void setUp() {
        AppProperties props = new AppProperties(
                new AppProperties.Jwt("secret-key-012345678901234567890123", 60, "test"),
                "./uploads",
                "Europe/Istanbul",
                new AppProperties.Cors(List.of("*")),
                new AppProperties.TableProps(5, 3),
                new AppProperties.OrderProps(5),
                new AppProperties.Ai("rule-based", 3));

        orderService = new OrderService(orderRepository, cafeTableRepository, menuItemRepository,
                staffUserRepository, props, Clock.fixed(NOW, ZoneOffset.UTC));

        table = new CafeTable();
        table.setTableId(1);
        table.setTableNumber("T01");
        table.setStatus(TableStatus.OCCUPIED);
        table.setActive(true);

        latte = new MenuItem();
        latte.setItemId(2);
        latte.setName("Classic Latte");
        latte.setCategory("Hot Coffee");
        latte.setPrice(new BigDecimal("180.00"));
        latte.setRemovableIngredients(List.of("Milk Foam"));
        latte.setStockQuantity(20);
        latte.setAvailable(true);

        MenuItemSize large = new MenuItemSize();
        large.setMenuItem(latte);
        large.setSizeCode("L");
        large.setSizeLabel("Large");
        large.setPriceDelta(new BigDecimal("40.00"));
        large.setDefaultSize(false);
        latte.setSizes(List.of(large));

        MenuAddOn oatMilk = new MenuAddOn();
        oatMilk.setAddonId(2);
        oatMilk.setName("Oat Milk");
        oatMilk.setAddonGroup("Milk options");
        oatMilk.setExtraPrice(new BigDecimal("45.00"));
        oatMilk.setAvailable(true);
        latte.setAddOns(Set.of(oatMilk));
    }

    @Test
    void createOrderCalculatesServerSidePriceAndSetsExpiration() {
        when(cafeTableRepository.findById(1)).thenReturn(Optional.of(table));
        when(orderRepository.existsByGuestSessionIdAndStatus("guest-1", OrderStatus.UNDER_REVIEW)).thenReturn(false);
        when(menuItemRepository.findAllById(any())).thenReturn(List.of(latte));
        when(menuItemRepository.decrementStock(2, 2)).thenReturn(1);
        when(orderRepository.existsByOrderCode(anyString())).thenReturn(false);
        when(orderRepository.saveAndFlush(any(Order.class))).thenAnswer(inv -> {
            Order o = inv.getArgument(0);
            o.setOrderId(10);
            return o;
        });

        CreateOrderRequest req = new CreateOrderRequest(
                1, "guest-1", "Ali", "Az sıcak olsun",
                List.of(new OrderItemRequest(2, 2, "L", List.of(2), List.of("milk foam"))));

        OrderResponse resp = orderService.createOrder(req);

        // (180 + 40 + 45) * 2 = 530.00
        assertThat(resp.totalAmount()).isEqualByComparingTo("530.00");
        assertThat(resp.status()).isEqualTo(OrderStatus.UNDER_REVIEW);
        assertThat(resp.expiresAt()).isEqualTo(NOW.plusSeconds(300));
        assertThat(resp.remainingSeconds()).isEqualTo(300L);
        assertThat(resp.items()).hasSize(1);
        assertThat(resp.items().get(0).sizeLabel()).isEqualTo("Large");
        assertThat(resp.items().get(0).unitPrice()).isEqualByComparingTo("265.00");
        assertThat(resp.items().get(0).selectedAddOns()).containsExactly("Oat Milk");
        assertThat(resp.items().get(0).removedIngredients()).containsExactly("Milk Foam");
    }

    @Test
    void createOrderThrowsConflictWhenAtomicStockDecrementFails() {
        when(cafeTableRepository.findById(1)).thenReturn(Optional.of(table));
        when(orderRepository.existsByGuestSessionIdAndStatus("guest-1", OrderStatus.UNDER_REVIEW)).thenReturn(false);
        when(menuItemRepository.findAllById(any())).thenReturn(List.of(latte));
        when(menuItemRepository.decrementStock(2, 5)).thenReturn(0);

        CreateOrderRequest req = new CreateOrderRequest(
                1, "guest-1", null, null,
                List.of(new OrderItemRequest(2, 5, "L", null, null)));

        assertThatThrownBy(() -> orderService.createOrder(req))
                .isInstanceOf(ConflictException.class);
    }

    @Test
    void createOrderRejectsSecondOpenCartForSameGuest() {
        when(cafeTableRepository.findById(1)).thenReturn(Optional.of(table));
        when(orderRepository.existsByGuestSessionIdAndStatus("guest-1", OrderStatus.UNDER_REVIEW)).thenReturn(true);

        CreateOrderRequest req = new CreateOrderRequest(
                1, "guest-1", null, null,
                List.of(new OrderItemRequest(2, 1, "L", null, null)));

        assertThatThrownBy(() -> orderService.createOrder(req))
                .isInstanceOf(ConflictException.class);
    }

    @Test
    void cancelAndExpireRestoreStockAtomically() {
        Order order = new Order();
        order.setOrderId(55);
        order.setOrderCode("SC-9999");
        order.setTable(table);
        order.setGuestSessionId("guest-1");
        order.setStatus(OrderStatus.UNDER_REVIEW);
        order.setExpiresAt(NOW.minusSeconds(10));
        OrderItem oi = new OrderItem();
        oi.setMenuItem(latte);
        oi.setQuantity(3);
        oi.setUnitPrice(new BigDecimal("180.00"));
        order.addItem(oi);

        when(orderRepository.findByIdForUpdate(55)).thenReturn(Optional.of(order));

        OrderResponse cancelled = orderService.cancelOrder(55, "guest-1");
        assertThat(cancelled.status()).isEqualTo(OrderStatus.CANCELLED);
        assertThat(cancelled.remainingSeconds()).isZero();
        verify(menuItemRepository).incrementStock(2, 3);

        order.setStatus(OrderStatus.UNDER_REVIEW);
        boolean expired = orderService.expireOrder(55, NOW);
        assertThat(expired).isTrue();
        assertThat(order.getStatus()).isEqualTo(OrderStatus.EXPIRED);
    }

    @Test
    void getOrderEnforcesGuestOwnershipAndAllowsStaff() {
        Order order = new Order();
        order.setOrderId(70);
        order.setOrderCode("SC-7070");
        order.setTable(table);
        order.setGuestSessionId("guest-owner");
        order.setStatus(OrderStatus.UNDER_REVIEW);
        order.setCreatedAt(NOW);
        order.setExpiresAt(NOW.plusSeconds(120));

        assertThatThrownBy(() -> orderService.getOrder(70, null, false))
                .isInstanceOf(BadRequestException.class);

        when(orderRepository.findById(70)).thenReturn(Optional.of(order));

        assertThatThrownBy(() -> orderService.getOrder(70, "other-guest", false))
                .isInstanceOf(AccessDeniedException.class);

        OrderResponse guestView = orderService.getOrder(70, "guest-owner", false);
        assertThat(guestView.orderId()).isEqualTo(70);
        assertThat(guestView.remainingSeconds()).isEqualTo(120L);

        OrderResponse staffView = orderService.getOrder(70, null, true);
        assertThat(staffView.orderId()).isEqualTo(70);
    }
}
