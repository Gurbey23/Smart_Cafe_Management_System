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
                .orElseThrow(() -> new ResourceNotFoundException("Masa bulunamadı: " + request.tableId()));
        if (!table.isActive()) {
            throw new ResourceNotFoundException("Masa aktif değil: " + request.tableId());
        }
        if (table.getStatus() == TableStatus.RESERVED) {
            throw new ConflictException("Rezerve masaya sipariş verilemez.");
        }

        if (orderRepository.existsByGuestSessionIdAndStatus(guestSessionId, OrderStatus.UNDER_REVIEW)) {
            throw new ConflictException("Bu misafir oturumunun zaten ödeme bekleyen (UNDER_REVIEW) bir siparişi var.");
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
                throw new ResourceNotFoundException("Menü ürünü bulunamadı: " + itemId);
            }
            int updated = menuItemRepository.decrementStock(itemId, totalQty);
            if (updated == 0) {
                throw new ConflictException("Ürün stokta yok veya satışa kapalı: " + menuItem.getName());
            }
        }

        Instant now = clock.instant();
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
        return OrderResponse.from(saved);
    }

    @Transactional
    public OrderResponse cancelOrder(Integer orderId, String guestSessionId) {
        if (!StringUtils.hasText(guestSessionId)) {
            throw new BadRequestException("guestSessionId zorunludur.");
        }
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Sipariş bulunamadı: " + orderId));

        if (!order.getGuestSessionId().equals(guestSessionId.trim())) {
            throw new AccessDeniedException("Bu siparişi iptal etme yetkiniz yok.");
        }
        if (order.getStatus() != OrderStatus.UNDER_REVIEW) {
            throw new ConflictException("Sadece UNDER_REVIEW durumundaki siparişler iptal edilebilir.");
        }

        order.setStatus(OrderStatus.CANCELLED);
        restoreStockForOrder(order);
        return OrderResponse.from(order);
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
    public OrderResponse getOrder(Integer orderId) {
        Order order = orderRepository.findById(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Sipariş bulunamadı: " + orderId));
        return OrderResponse.from(order);
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getGuestOrders(String guestSessionId) {
        if (!StringUtils.hasText(guestSessionId)) {
            throw new BadRequestException("guestSessionId parametresi zorunludur.");
        }
        return orderRepository.findByGuestSessionIdOrderByCreatedAtDesc(guestSessionId.trim()).stream()
                .map(OrderResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getBaristaQueue() {
        return orderRepository.findByStatusInOrderByCreatedAtAsc(BARISTA_QUEUE_STATUSES).stream()
                .map(OrderResponse::from)
                .toList();
    }

    @Transactional
    public OrderResponse updateBaristaStatus(Integer orderId, OrderStatus targetStatus, Integer staffUserId) {
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Sipariş bulunamadı: " + orderId));

        Instant now = clock.instant();
        if (order.getStatus() == OrderStatus.PAID && targetStatus == OrderStatus.PREPARING) {
            order.setStatus(OrderStatus.PREPARING);
            order.setPreparingAt(now);
        } else if (order.getStatus() == OrderStatus.PREPARING && targetStatus == OrderStatus.READY) {
            order.setStatus(OrderStatus.READY);
            order.setReadyAt(now);
        } else {
            throw new ConflictException("Geçersiz barista durum geçişi: " + order.getStatus() + " -> " + targetStatus);
        }

        StaffUser staff = staffUserRepository.getReferenceById(staffUserId);
        order.setHandledBy(staff);
        return OrderResponse.from(order);
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> getWaiterReadyOrders() {
        return orderRepository.findByStatusOrderByTableNumber(OrderStatus.READY).stream()
                .map(OrderResponse::from)
                .toList();
    }

    @Transactional
    public OrderResponse markServed(Integer orderId, Integer staffUserId) {
        Order order = orderRepository.findByIdForUpdate(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Sipariş bulunamadı: " + orderId));

        if (order.getStatus() != OrderStatus.READY) {
            throw new ConflictException("Sadece READY durumundaki siparişler SERVED yapılabilir. Mevcut durum: "
                    + order.getStatus());
        }

        order.setStatus(OrderStatus.SERVED);
        order.setServedAt(clock.instant());
        if (order.getHandledBy() == null) {
            order.setHandledBy(staffUserRepository.getReferenceById(staffUserId));
        }
        return OrderResponse.from(order);
    }

    private OrderItem buildOrderItem(MenuItem menuItem, OrderItemRequest req) {
        BigDecimal unitPrice = menuItem.getPrice();

        String selectedSize = null;
        List<MenuItemSize> availableSizes = menuItem.getSizes();
        if (availableSizes == null || availableSizes.isEmpty()) {
            if (StringUtils.hasText(req.sizeCode())) {
                throw new BadRequestException("Bu ürün için boyut seçimi yok: " + menuItem.getName());
            }
        } else {
            MenuItemSize chosenSize;
            if (StringUtils.hasText(req.sizeCode())) {
                String requestedCode = req.sizeCode().trim().toUpperCase(Locale.ROOT);
                chosenSize = availableSizes.stream()
                        .filter(s -> s.getSizeCode().equalsIgnoreCase(requestedCode))
                        .findFirst()
                        .orElseThrow(() -> new BadRequestException(
                                menuItem.getName() + " için geçersiz boyut: " + requestedCode));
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
                    throw new BadRequestException("Ekstra seçenek bu ürüne ait değil (addonId=" + addOnId + ")");
                }
                if (!addOn.isAvailable()) {
                    throw new BadRequestException("Ekstra seçenek şu anda mevcut değil: " + addOn.getName());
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
                            menuItem.getName() + " üründen çıkarılamaz malzeme: " + rawIngredient);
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
