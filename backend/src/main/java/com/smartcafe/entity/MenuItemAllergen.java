package com.smartcafe.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "menu_item_allergen")
@Getter
@Setter
@NoArgsConstructor
public class MenuItemAllergen {

    @EmbeddedId
    private MenuItemAllergenId id = new MenuItemAllergenId();

    @MapsId("itemId")
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "item_id")
    private MenuItem menuItem;

    @MapsId("allergenId")
    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "allergen_id")
    private Allergen allergen;

    @Column(name = "contains_trace", nullable = false)
    private boolean containsTrace;

    public MenuItemAllergen(MenuItem menuItem, Allergen allergen, boolean containsTrace) {
        this.menuItem = menuItem;
        this.allergen = allergen;
        this.containsTrace = containsTrace;
        this.id = new MenuItemAllergenId(menuItem.getItemId(), allergen.getAllergenId());
    }
}
