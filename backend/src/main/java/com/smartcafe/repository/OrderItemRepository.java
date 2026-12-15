package com.smartcafe.repository;

import com.smartcafe.entity.OrderItem;
import org.springframework.data.jpa.repository.JpaRepository;

public interface OrderItemRepository extends JpaRepository<OrderItem, Integer> {

    boolean existsByMenuItemItemId(Integer itemId);
}
