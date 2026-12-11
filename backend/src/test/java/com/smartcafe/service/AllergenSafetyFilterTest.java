package com.smartcafe.service;

import com.smartcafe.entity.MenuItem;
import com.smartcafe.repository.MenuItemRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AllergenSafetyFilterTest {

    @Mock
    private MenuItemRepository menuItemRepository;

    @InjectMocks
    private AllergenSafetyFilter filter;

    @Test
    void dairyFilterPreservesPlantMilksAndPeanutButterWhileExcludingHiddenDairy() {
        MenuItem icedOatLatte = item(5, "Iced Oat Latte", "Cold-brewed espresso, oat milk, ice cubes.");
        MenuItem chiaPudding = item(12, "Chia Pudding", "Chia seeds, coconut milk, maple syrup, strawberries.");
        MenuItem peanutOatBar = item(16, "Peanut Butter Oat Bar",
                "Gluten-free rolled oats, roasted peanut butter, medjool dates, cocoa powder.");
        MenuItem hiddenCream = item(99, "Secret Soup", "Fresh heavy cream, potatoes, salt.");

        when(menuItemRepository.findOrderableItemsExcludingAllergens(List.of("DAIRY")))
                .thenReturn(List.of(icedOatLatte, chiaPudding, peanutOatBar, hiddenCream));

        List<MenuItem> safe = filter.filterSafeOrderableItems(List.of("süt", "Dairy"));

        assertThat(safe)
                .extracting(MenuItem::getName)
                .containsExactly("Iced Oat Latte", "Chia Pudding", "Peanut Butter Oat Bar");
        verify(menuItemRepository).findOrderableItemsExcludingAllergens(List.of("DAIRY"));
    }

    @Test
    void glutenFilterPreservesGlutenFreeOatsAndExcludesWheat() {
        MenuItem peanutOatBar = item(16, "Peanut Butter Oat Bar",
                "Gluten-free rolled oats, roasted peanut butter, medjool dates.");
        MenuItem hiddenWheat = item(100, "Mystery Cake", "Sugar, wheat flour, water.");

        when(menuItemRepository.findOrderableItemsExcludingAllergens(List.of("GLUTEN")))
                .thenReturn(List.of(peanutOatBar, hiddenWheat));

        List<MenuItem> safe = filter.filterSafeOrderableItems(List.of("gluten"));

        assertThat(safe).extracting(MenuItem::getName).containsExactly("Peanut Butter Oat Bar");
    }

    @Test
    void normalizesTurkishAndEnglishAliases() {
        List<String> normalized = filter.normalizeAllergens(List.of("fındık, yer fıstığı", "laktoz", "eggs", "soya"));

        assertThat(normalized).containsExactly("TREE_NUTS", "PEANUTS", "DAIRY", "EGGS", "SOY");
    }

    @Test
    void emptyAllergenListUsesOrderableQueryDirectly() {
        MenuItem espresso = item(1, "Espresso", "Finely ground roasted coffee beans, hot filtered water.");
        when(menuItemRepository.findOrderableItems()).thenReturn(List.of(espresso));

        List<MenuItem> safe = filter.filterSafeOrderableItems(List.of());

        assertThat(safe).hasSize(1);
        verify(menuItemRepository).findOrderableItems();
    }

    private static MenuItem item(int id, String name, String ingredients) {
        MenuItem m = new MenuItem();
        m.setItemId(id);
        m.setName(name);
        m.setCategory("Test");
        m.setPrice(BigDecimal.TEN);
        m.setIngredients(ingredients);
        m.setAvailable(true);
        m.setStockQuantity(10);
        return m;
    }
}
