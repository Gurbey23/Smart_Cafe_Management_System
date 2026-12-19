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
import com.smartcafe.entity.StaffUser;
import com.smartcafe.enums.OrderStatus;
import com.smartcafe.enums.TableStatus;
import com.smartcafe.exception.BadRequestException;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.exception.ResourceNotFoundException;
import com.smartcafe.repository.CafeTableRepository;
import com.smartcafe.repository.MenuItemRepository;
import com.smartcafe.repository.OrderRepository;
import com.smartcafe.repository.StaffUserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class OrderService {

    private static final String CODE_CHARS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final List<OrderStatus> BARISTA_QUEUE_STATUSES = List.of(OrderStatus.PAID, OrderStatus.PREPARING);

    private final OrderRepository orderRepository;
    private final CafeTableRepository cafeTableRepository;
    private final MenuItemRepository menuItemRepository;
    private final StaffUserRepository staffUserRepository;
    private final AppProperties props;
    private final Clock clock;
    private final SecureRandom secureRandom = new SecureRandom();

    @Transactional
    public OrderResponse createOrder(CreateOrderRequest request) {
        String guestSessionId = request.guestSessionId().trim();

        CafeTable table = cafeTableRepository.findById(request.tableId())
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + request.tableId()));
        if (!table.isActive()) {
            throw new ResourceNotFoundException("Table is not active: " + request.tableId());
        }
        if (table.getStatus() == TableStatus.RESERVED) {
            throw new ConflictException("Cannot place an order on a reserved table.");
        }
        Instant now = clock.instant();
        if (table.getSessionExpiresAt() != null && !table.getSessionExpiresAt().isAfter(now)) {
            throw new ConflictException("Table session has expired. Please start a new session.");
        }

        if (orderRepository.existsByGuestSessionIdAndStatus(guestSessionId, OrderStatus.UNDER_REVIEW)) {
            throw new ConflictException("This guest session already has an open order awaiting payment (UNDER_REVIEW).");
        }

        // Aggregate requested quantities per itemId in deterministic sorted order to avoid DB deadlocks.
        Map<Integer, Integer> qtyByItemId = new TreeMap<>();
        for (OrderItemRequest itemReq : request.items()) {
            qtyByItemId.merge(itemReq.itemId(), itemReq.quantity(), Integer::sum);
        }

        Map<Integer, MenuItem> menuItemsById = menuItemRepository.findAllById(qtyByItemId.keySet()).stream()
                .collect(Collectors.toMap(MenuItem::getItemId, Function.identity()));

        for (Map.Entry<Integer, Integer> entry : qtyByItemId.entrySet()) {
            Integer itemId = entry.getKey();
            int totalQty = entry.getValue();
            MenuItem menuItem = menuItemsById.get(itemId);
            if (menuItem == null) {
                throw new ResourceNotFoundException("Menu item not found: " + itemId);
            }
            int updated = menuItemRepository.decrementStock(itemId, totalQty);
            if (updated == 0) {
                throw new ConflictException("Item is out of stock or unavailable: " + menuItem.getName());
            }
        }

        Order order = new Order();
        order.setOrderCode(generateUniqueOrderCode());
        order.setTable(table);
        order.setGuestSessionId(guestSessionId);
        order.setGuestLabel(StringUtils.hasText(request.guestLabel()) ? request.guestLabel().trim() : null);
        order.setOrderType("DINE_IN");
        order.setStatus(OrderStatus.UNDER_REVIEW);
        order.setCustomerNote(StringUtils.hasText(request.customerNote()) ? request.customerNote().trim() : null);
        order.setCreatedAt(now);
        order.setExpiresAt(now.plus(props.order().reviewMinutes(), ChronoUnit.MINUTES));

        BigDecimal totalAmount = BigDecimal.ZERO;
        for (OrderItemRequest itemReq : request.items()) {
            MenuItem menuItem = menuItemsById.get(itemReq.itemId());
            OrderItem orderItem = buildOrderItem(menuItem, itemReq);
            order.addItem(orderItem);
            totalAmount = totalAmount.add(orderItem.getLineTotal());
        }
        order.setTotalAmount(totalAmount);

        Order saved = orderRepository.saveAndFlush(order);
        return OrderResponse.from(saved, now);
    }

    @Transactional
    public OrderResponse cancelOrder(Integer orderId, String guestSessionId) {
        if (!StringUtils.hasText(guestSessionId)) {
            throw new BadRequestException("guestSessionId is required.");
        }
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Order not found: " + orderId));

        if (!order.getGuestSessionId().equals(guestSessionId.trim())) {
            throw new AccessDeniedException("You do not have permission to cancel this order.");
        }
        if (order.getStatus() != OrderStatus.UNDER_REVIEW) {
            throw new ConflictException("Only UNDER_REVIEW orders can be cancelled.");
        }

        order.setStatus(OrderStatus.CANCELLED);
        restoreStockForOrder(order);
        return OrderResponse.from(order, clock.instant());
    }

    @Transactional
    public boolean expireOrder(Integer orderId, Instant now) {
        Order order = orderRepository.findByIdForUpdate(orderId).orElse(null);
        if (order == null
                || order.getStatus() != OrderStatus.UNDER_REVIEW
                || !order.getExpiresAt().isBefore(now)) {
            return false;
        }
        order.setStatus(OrderStatus.EXPIRED);
        restoreStockForOrder(order);
        return true;
    }

    @Transactional(readOnly = true)
    public OrderResponse getOrder(Integer orderId, String guestSessionId, boolean isStaff) {
        if (!isStaff && !StringUtils.hasText(guestSessionId)) {
            throw new BadRequestException("guestSessionId is required to view order details.");
        }
        Order order = orderRepository.findById(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Order not found: " + orderId));
        if (!isStaff && !order.getGuestSessionId().equals(guestSessionId.trim())) {
            throw new AccessDeniedException("You do not have permission to view this order.");
        }
        return OrderResponse.from(order, clock.instant());
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getGuestOrders(String guestSessionId, Integer tableId) {
        if (!StringUtils.hasText(guestSessionId)) {
            throw new BadRequestException("guestSessionId parameter is required.");
        }
        Instant now = clock.instant();
        List<Order> orders = tableId != null
                ? orderRepository.findByGuestSessionIdAndTableTableIdOrderByCreatedAtDesc(guestSessionId.trim(), tableId)
                : orderRepository.findByGuestSessionIdOrderByCreatedAtDesc(guestSessionId.trim());
        return orders.stream()
                .map(order -> OrderResponse.from(order, now))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getBaristaQueue() {
        Instant now = clock.instant();
        return orderRepository.findByStatusInOrderByCreatedAtAsc(BARISTA_QUEUE_STATUSES).stream()
                .map(order -> OrderResponse.from(order, now))
                .toList();
    }

    @Transactional
    public OrderResponse updateBaristaStatus(Integer orderId, OrderStatus targetStatus, Integer staffUserId) {
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Order not found: " + orderId));

        Instant now = clock.instant();
        if (order.getStatus() == OrderStatus.PAID && targetStatus == OrderStatus.PREPARING) {
            order.setStatus(OrderStatus.PREPARING);
            order.setPreparingAt(now);
        } else if (order.getStatus() == OrderStatus.PREPARING && targetStatus == OrderStatus.READY) {
            order.setStatus(OrderStatus.READY);
            order.setReadyAt(now);
        } else {
            throw new ConflictException("Invalid barista status transition: " + order.getStatus() + " -> " + targetStatus);
        }

        StaffUser staff = staffUserRepository.getReferenceById(staffUserId);
        order.setHandledBy(staff);
        return OrderResponse.from(order, now);
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getWaiterReadyOrders() {
        Instant now = clock.instant();
        return orderRepository.findByStatusOrderByTableNumber(OrderStatus.READY).stream()
                .map(order -> OrderResponse.from(order, now))
                .toList();
    }

    @Transactional
    public OrderResponse markServed(Integer orderId, Integer staffUserId) {
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Order not found: " + orderId));

        if (order.getStatus() != OrderStatus.READY) {
            throw new ConflictException("Only READY orders can be marked as SERVED. Current status: "
                    + order.getStatus());
        }

        Instant now = clock.instant();
        order.setStatus(OrderStatus.SERVED);
        order.setServedAt(now);
        if (order.getHandledBy() == null) {
            order.setHandledBy(staffUserRepository.getReferenceById(staffUserId));
        }
        return OrderResponse.from(order, now);
    }

    private OrderItem buildOrderItem(MenuItem menuItem, OrderItemRequest req) {
        BigDecimal unitPrice = menuItem.getPrice();

        String selectedSize = null;
        List<MenuItemSize> availableSizes = menuItem.getSizes();
        if (availableSizes == null || availableSizes.isEmpty()) {
            if (StringUtils.hasText(req.sizeCode())) {
                throw new BadRequestException("Size selection is not supported for item: " + menuItem.getName());
            }
        } else {
            MenuItemSize chosenSize;
            if (StringUtils.hasText(req.sizeCode())) {
                String requestedCode = req.sizeCode().trim().toUpperCase(Locale.ROOT);
                chosenSize = availableSizes.stream()
                        .filter(s -> s.getSizeCode().equalsIgnoreCase(requestedCode))
                        .findFirst()
                        .orElseThrow(() -> new BadRequestException(
                                "Invalid size '" + requestedCode + "' for item: " + menuItem.getName()));
            } else {
                chosenSize = availableSizes.stream()
                        .filter(MenuItemSize::isDefaultSize)
                        .findFirst()
                        .orElse(availableSizes.get(0));
            }
            selectedSize = chosenSize.getSizeCode();
            unitPrice = unitPrice.add(chosenSize.getPriceDelta());
        }

        List<String> selectedAddOnNames = new ArrayList<>();
        if (req.addOnIds() != null && !req.addOnIds().isEmpty()) {
            Map<Integer, MenuAddOn> allowedAddOns = menuItem.getAddOns().stream()
                    .collect(Collectors.toMap(MenuAddOn::getAddonId, Function.identity()));
            for (Integer addOnId : new LinkedHashSet<>(req.addOnIds())) {
                MenuAddOn addOn = allowedAddOns.get(addOnId);
                if (addOn == null) {
                    throw new BadRequestException("Add-on does not belong to this menu item (addonId=" + addOnId + ").");
                }
                if (!addOn.isAvailable()) {
                    throw new BadRequestException("Add-on is currently unavailable: " + addOn.getName());
                }
                unitPrice = unitPrice.add(addOn.getExtraPrice());
                selectedAddOnNames.add(addOn.getName());
            }
        }

        List<String> removed = new ArrayList<>();
        if (req.removedIngredients() != null && !req.removedIngredients().isEmpty()) {
            Map<String, String> removableMap = menuItem.getRemovableIngredients().stream()
                    .collect(Collectors.toMap(s -> s.toLowerCase(Locale.ROOT), Function.identity(), (a, b) -> a));
            Set<String> seenRemoved = new LinkedHashSet<>();
            for (String rawIngredient : req.removedIngredients()) {
                String canonical = removableMap.get(rawIngredient.trim().toLowerCase(Locale.ROOT));
                if (canonical == null) {
                    throw new BadRequestException(
                            "Ingredient '" + rawIngredient + "' cannot be removed from: " + menuItem.getName());
                }
                if (seenRemoved.add(canonical)) {
                    removed.add(canonical);
                }
            }
        }

        OrderItem oi = new OrderItem();
        oi.setMenuItem(menuItem);
        oi.setQuantity(req.quantity());
        oi.setSelectedSize(selectedSize);
        oi.setUnitPrice(unitPrice);
        oi.setSelectedAddOns(selectedAddOnNames);
        oi.setRemovedIngredients(removed);
        return oi;
    }

    private void restoreStockForOrder(Order order) {
        Map<Integer, Integer> restoreMap = new TreeMap<>();
        for (OrderItem item : order.getItems()) {
            restoreMap.merge(item.getMenuItem().getItemId(), item.getQuantity(), Integer::sum);
        }
        for (Map.Entry<Integer, Integer> entry : restoreMap.entrySet()) {
            menuItemRepository.incrementStock(entry.getKey(), entry.getValue());
        }
    }

    private String generateUniqueOrderCode() {
        String code;
        do {
            StringBuilder sb = new StringBuilder("SC-");
            for (int i = 0; i < 4; i++) {
                sb.append(CODE_CHARS.charAt(secureRandom.nextInt(CODE_CHARS.length())));
            }
            code = sb.toString();
        } while (orderRepository.existsByOrderCode(code));
        return code;
    }
}
