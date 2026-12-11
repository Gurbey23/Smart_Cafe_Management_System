package com.smartcafe.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;

@Entity
@Table(name = "menu_add_on")
@Getter
@Setter
@NoArgsConstructor
public class MenuAddOn {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "addon_id")
    private Integer addonId;

    @Column(name = "name", nullable = false, unique = true, length = 100)
    private String name;

    @Column(name = "addon_group", nullable = false, length = 60)
    private String addonGroup = "Extras";

    @Column(name = "extra_price", nullable = false, precision = 10, scale = 2)
    private BigDecimal extraPrice;

    @Column(name = "is_available", nullable = false)
    private boolean available = true;
}
