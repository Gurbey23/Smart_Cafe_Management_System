package com.smartcafe.repository;

import com.smartcafe.entity.MenuItemSize;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface MenuItemSizeRepository extends JpaRepository<MenuItemSize, Integer> {

    List<MenuItemSize> findByMenuItemItemIdOrderByPriceDeltaAsc(Integer itemId);
}
