package com.smartcafe.dto.menu;

import com.smartcafe.entity.Allergen;
import com.smartcafe.entity.MenuItemAllergen;

/**
 * Allergen information of a menu item. In requests either {@code allergenId} or {@code badgeCode} identifies it.
 */
public record AllergenDto(
        Integer allergenId,
        String name,
        String badgeCode,
        String severityNote,
        Boolean containsTrace
) {
    public static AllergenDto from(MenuItemAllergen mia) {
        Allergen a = mia.getAllergen();
        return new AllergenDto(a.getAllergenId(), a.getName(), a.getBadgeCode(), a.getSeverityNote(), mia.isContainsTrace());
    }

    public static AllergenDto from(Allergen a) {
        return new AllergenDto(a.getAllergenId(), a.getName(), a.getBadgeCode(), a.getSeverityNote(), null);
    }
}
