package com.smartcafe.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

@Entity
@Table(name = "menu_item")
@Getter
@Setter
@NoArgsConstructor
public class MenuItem {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "item_id")
    private Integer itemId;

    @Column(name = "name", nullable = false, unique = true, length = 120)
    private String name;

    @Column(name = "category", nullable = false, length = 60)
    private String category;

    @Column(name = "price", nullable = false, precision = 10, scale = 2)
    private BigDecimal price;

    @Column(name = "description", nullable = false, columnDefinition = "text")
    private String description = "";

    @Column(name = "calories", nullable = false)
    private Integer calories = 0;

    @Column(name = "ingredients", nullable = false, columnDefinition = "text")
    private String ingredients;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "removable_ingredients", nullable = false, columnDefinition = "jsonb")
    private List<String> removableIngredients = new ArrayList<>();

    @Column(name = "stock_quantity", nullable = false)
    private Integer stockQuantity = 20;

    @Column(name = "low_stock_threshold", nullable = false)
    private Integer lowStockThreshold = 5;

    @Column(name = "image_url", length = 255)
    private String imageUrl;

    @Column(name = "is_available", nullable = false)
    private boolean available = true;

    @OneToMany(mappedBy = "menuItem", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("priceDelta ASC")
    private List<MenuItemSize> sizes = new ArrayList<>();

    @ManyToMany
    @JoinTable(name = "menu_item_add_on",
            joinColumns = @JoinColumn(name = "item_id"),
            inverseJoinColumns = @JoinColumn(name = "addon_id"))
    @OrderBy("addonId ASC")
    private Set<MenuAddOn> addOns = new LinkedHashSet<>();

    @OneToMany(mappedBy = "menuItem", cascade = CascadeType.ALL, orphanRemoval = true)
    private List<MenuItemAllergen> allergens = new ArrayList<>();

    public boolean isLowStock() {
        return stockQuantity != null && lowStockThreshold != null && stockQuantity <= lowStockThreshold;
    }
}
