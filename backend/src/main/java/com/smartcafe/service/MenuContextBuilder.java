package com.smartcafe.service;

import com.smartcafe.entity.MenuAddOn;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.entity.MenuItemSize;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.stream.Collectors;

@Component
@RequiredArgsConstructor
public class MenuContextBuilder {

    private final AllergenSafetyFilter allergenSafetyFilter;

    public String build(List<MenuItem> safeItems, List<String> selectedAllergens) {
        StringBuilder sb = new StringBuilder();
        for (MenuItem item : safeItems) {
            sb.append('[').append(item.getItemId()).append("] ")
              .append(item.getName())
              .append(" | ").append(item.getCategory())
              .append(" | ").append(formatPrice(item.getPrice())).append(" TRY")
              .append(" | ").append(item.getCalories()).append(" kcal\n");

            if (hasText(item.getDescription())) {
                sb.append("  Description: ").append(item.getDescription()).append('\n');
            }
            sb.append("  Ingredients: ").append(item.getIngredients()).append('\n');

            String sizes = formatSizes(item.getSizes());
            if (!sizes.isEmpty()) {
                sb.append("  Sizes: ").append(sizes).append('\n');
            }

            String addOns = formatAddOns(item.getAddOns(), selectedAllergens);
            if (!addOns.isEmpty()) {
                sb.append("  Add-ons: ").append(addOns).append('\n');
            }
        }
        return sb.toString();
    }

    private String formatSizes(List<MenuItemSize> sizes) {
        if (sizes == null || sizes.isEmpty()) {
            return "";
        }
        return sizes.stream()
                .sorted(Comparator.comparing(MenuItemSize::getPriceDelta))
                .map(s -> s.getSizeLabel() + " (+" + formatPrice(s.getPriceDelta()) + " TRY"
                        + (s.isDefaultSize() ? ", default" : "") + ")")
                .collect(Collectors.joining(", "));
    }

    private String formatAddOns(Collection<MenuAddOn> addOns, List<String> selectedAllergens) {
        if (addOns == null || addOns.isEmpty()) {
            return "";
        }
        return addOns.stream()
                .filter(MenuAddOn::isAvailable)
                .filter(a -> !allergenSafetyFilter.containsAnyAllergenKeyword(a.getName(), selectedAllergens))
                .sorted(Comparator.comparing(MenuAddOn::getName))
                .map(a -> a.getName() + " (+" + formatPrice(a.getExtraPrice()) + " TRY)")
                .collect(Collectors.joining(", "));
    }

    private static String formatPrice(BigDecimal price) {
        return price == null ? "0.00" : price.setScale(2, RoundingMode.HALF_UP).toPlainString();
    }

    private static boolean hasText(String s) {
        return s != null && !s.isBlank();
    }
}
