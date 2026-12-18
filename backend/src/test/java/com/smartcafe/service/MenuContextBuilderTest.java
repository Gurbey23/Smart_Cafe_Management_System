package com.smartcafe.service;

import com.smartcafe.entity.MenuAddOn;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.entity.MenuItemSize;
import com.smartcafe.repository.MenuItemRepository;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

class MenuContextBuilderTest {

    private final MenuContextBuilder builder =
            new MenuContextBuilder(new AllergenSafetyFilter(mock(MenuItemRepository.class)));

    @Test
    void excludesAlmondMilkAddOnForTreeNutsAllergy() {
        String context = builder.build(List.of(latteWithMilkOptions()), List.of("TREE_NUTS"));

        assertThat(context).doesNotContain("Almond Milk");
        assertThat(context).contains("Oat Milk (+45.00 TRY)");
        assertThat(context).contains("Vanilla Syrup (+35.00 TRY)");
    }

    @Test
    void keepsAlmondMilkWhenOnlyDairyIsSelected() {
        String context = builder.build(List.of(latteWithMilkOptions()), List.of("DAIRY"));

        assertThat(context).contains("Almond Milk (+45.00 TRY)");
    }

    @Test
    void skipsUnavailableAddOns() {
        MenuItem latte = latteWithMilkOptions();
        latte.getAddOns().forEach(a -> {
            if (a.getName().equals("Vanilla Syrup")) {
                a.setAvailable(false);
            }
        });

        String context = builder.build(List.of(latte), List.of());

        assertThat(context).doesNotContain("Vanilla Syrup");
    }

    @Test
    void includesIdPriceCaloriesIngredientsAndSizeLabels() {
        MenuItem espresso = item(1, "Espresso", "Hot Coffee", "120.00", 5,
                "Finely ground roasted coffee beans, hot filtered water.");
        espresso.setSizes(new ArrayList<>(List.of(
                size("Double", "35.00", false),
                size("Single", "0.00", true))));

        String context = builder.build(List.of(espresso), List.of());

        assertThat(context).contains("[1] Espresso | Hot Coffee | 120.00 TRY | 5 kcal");
        assertThat(context).contains("Ingredients: Finely ground roasted coffee beans, hot filtered water.");
        assertThat(context).contains("Sizes: Single (+0.00 TRY, default), Double (+35.00 TRY)");
    }

    private static MenuItem latteWithMilkOptions() {
        MenuItem latte = item(2, "Classic Latte", "Hot Coffee", "180.00", 170,
                "Double espresso shot, steamed cow milk, light milk foam.");
        latte.setAddOns(new LinkedHashSet<>(List.of(
                addOn("Almond Milk", "45.00"),
                addOn("Oat Milk", "45.00"),
                addOn("Vanilla Syrup", "35.00"))));
        return latte;
    }

    private static MenuItem item(int id, String name, String category, String price, int calories, String ingredients) {
        MenuItem m = new MenuItem();
        m.setItemId(id);
        m.setName(name);
        m.setCategory(category);
        m.setPrice(new BigDecimal(price));
        m.setCalories(calories);
        m.setIngredients(ingredients);
        return m;
    }

    private static MenuAddOn addOn(String name, String price) {
        MenuAddOn a = new MenuAddOn();
        a.setName(name);
        a.setExtraPrice(new BigDecimal(price));
        a.setAvailable(true);
        return a;
    }

    private static MenuItemSize size(String label, String delta, boolean isDefault) {
        MenuItemSize s = new MenuItemSize();
        s.setSizeLabel(label);
        s.setPriceDelta(new BigDecimal(delta));
        s.setDefaultSize(isDefault);
        return s;
    }
}
