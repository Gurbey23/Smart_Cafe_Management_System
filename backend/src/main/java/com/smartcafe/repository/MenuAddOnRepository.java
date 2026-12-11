package com.smartcafe.repository;

import com.smartcafe.entity.MenuAddOn;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface MenuAddOnRepository extends JpaRepository<MenuAddOn, Integer> {

    List<MenuAddOn> findAllByOrderByAddonIdAsc();
}
