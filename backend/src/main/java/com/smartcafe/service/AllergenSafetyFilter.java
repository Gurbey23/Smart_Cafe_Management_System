package com.smartcafe.service;

import com.smartcafe.entity.MenuItem;
import com.smartcafe.repository.MenuItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * Deterministic allergen and availability safety filter.
 * Runs against PostgreSQL first (excluding unavailable, out-of-stock, and {@code menu_item_allergen}
 * matches regardless of {@code contains_trace}), then performs a second-layer keyword scan over {@code ingredients}.
 */
@Component
@RequiredArgsConstructor
public class AllergenSafetyFilter {

    private static final Map<String, String> ALIAS_TO_BADGE = Map.ofEntries(
            Map.entry("TREE_NUTS", "TREE_NUTS"),
            Map.entry("TREENUTS", "TREE_NUTS"),
            Map.entry("TREE_NUT", "TREE_NUTS"),
            Map.entry("NUTS", "TREE_NUTS"),
            Map.entry("FINDIK", "TREE_NUTS"),
            Map.entry("BADEM", "TREE_NUTS"),
            Map.entry("CEVIZ", "TREE_NUTS"),
            Map.entry("KURUYEMIS", "TREE_NUTS"),
            Map.entry("PEANUTS", "PEANUTS"),
            Map.entry("PEANUT", "PEANUTS"),
            Map.entry("YER_FISTIGI", "PEANUTS"),
            Map.entry("FISTIK", "PEANUTS"),
            Map.entry("DAIRY", "DAIRY"),
            Map.entry("DAIRY_MILK_PRODUCTS", "DAIRY"),
            Map.entry("MILK", "DAIRY"),
            Map.entry("LACTOSE", "DAIRY"),
            Map.entry("SUT", "DAIRY"),
            Map.entry("LAKTOZ", "DAIRY"),
            Map.entry("GLUTEN", "GLUTEN"),
            Map.entry("WHEAT", "GLUTEN"),
            Map.entry("BUGDAY", "GLUTEN"),
            Map.entry("SOY", "SOY"),
            Map.entry("SOYA", "SOY"),
            Map.entry("EGGS", "EGGS"),
            Map.entry("EGG", "EGGS"),
            Map.entry("YUMURTA", "EGGS")
    );

    private static final Pattern PLANT_MILK_OR_NON_DAIRY_BUTTER = Pattern.compile(
            "\\b(oat milk|soy milk|coconut milk|almond milk|rice milk|peanut butter|almond butter|cocoa butter|shea butter)\\b",
            Pattern.CASE_INSENSITIVE);

    private static final Pattern GLUTEN_FREE_PHRASE = Pattern.compile(
            "\\bgluten[-\\s]?free\\b",
            Pattern.CASE_INSENSITIVE);

    private static final Map<String, Pattern> INGREDIENT_PATTERNS = Map.of(
            "DAIRY", Pattern.compile("\\b(milk|cow milk|cream|heavy cream|butter|cheese|mozzarella|cheddar|parmesan|cream cheese|yogurt|whey|casein|lactose)\\b", Pattern.CASE_INSENSITIVE),
            "GLUTEN", Pattern.compile("\\b(wheat|flour|bread|ciabatta|tortilla|gluten|barley|rye|brioche)\\b", Pattern.CASE_INSENSITIVE),
            "TREE_NUTS", Pattern.compile("\\b(almond|almonds|hazelnut|hazelnuts|walnut|walnuts|pine nut|pine nuts|cashew|cashews|pistachio|pistachios|pecan|pecans|pesto)\\b", Pattern.CASE_INSENSITIVE),
            "PEANUTS", Pattern.compile("\\b(peanut|peanuts|peanut butter)\\b", Pattern.CASE_INSENSITIVE),
            "SOY", Pattern.compile("\\b(soy|soya|soy milk|soy sauce|soy lecithin|tofu|edamame)\\b", Pattern.CASE_INSENSITIVE),
            "EGGS", Pattern.compile("\\b(egg|eggs|egg white|egg yolk|mayonnaise)\\b", Pattern.CASE_INSENSITIVE)
    );

    private final MenuItemRepository menuItemRepository;

    public List<String> normalizeAllergens(List<String> rawAllergens) {
        if (rawAllergens == null || rawAllergens.isEmpty()) {
            return List.of();
        }
        Set<String> normalized = new LinkedHashSet<>();
        for (String entry : rawAllergens) {
            if (!StringUtils.hasText(entry)) {
                continue;
            }
            for (String part : entry.split(",")) {
                if (!StringUtils.hasText(part)) {
                    continue;
                }
                String key = normalizeToken(part);
                normalized.add(ALIAS_TO_BADGE.getOrDefault(key, key));
            }
        }
        return new ArrayList<>(normalized);
    }

    public List<MenuItem> filterSafeOrderableItems(List<String> rawAllergens) {
        List<String> codes = normalizeAllergens(rawAllergens);
        List<MenuItem> dbSafe = codes.isEmpty()
                ? menuItemRepository.findOrderableItems()
                : menuItemRepository.findOrderableItemsExcludingAllergens(codes);

        if (codes.isEmpty()) {
            return dbSafe;
        }

        return dbSafe.stream()
                .filter(item -> !containsAnyAllergenKeyword(item.getIngredients(), codes))
                .toList();
    }

    public boolean containsAnyAllergenKeyword(String ingredients, List<String> normalizedCodes) {
        if (!StringUtils.hasText(ingredients) || normalizedCodes == null || normalizedCodes.isEmpty()) {
            return false;
        }
        for (String code : normalizedCodes) {
            if (matchesIngredientKeyword(ingredients, code)) {
                return true;
            }
        }
        return false;
    }

    private static boolean matchesIngredientKeyword(String ingredients, String code) {
        String sanitized = ingredients;
        if ("DAIRY".equals(code)) {
            sanitized = PLANT_MILK_OR_NON_DAIRY_BUTTER.matcher(sanitized).replaceAll(" ");
        } else if ("GLUTEN".equals(code)) {
            sanitized = GLUTEN_FREE_PHRASE.matcher(sanitized).replaceAll(" ");
        }

        Pattern knownPattern = INGREDIENT_PATTERNS.get(code);
        if (knownPattern != null) {
            return knownPattern.matcher(sanitized).find();
        }
        String escaped = Pattern.quote(code.toLowerCase(Locale.ROOT).replace('_', ' '));
        return Pattern.compile("\\b" + escaped + "\\b", Pattern.CASE_INSENSITIVE).matcher(sanitized).find();
    }

    private static String normalizeToken(String raw) {
        String s = raw.trim()
                .replace('ı', 'i')
                .replace('İ', 'I')
                .replace('ş', 's')
                .replace('Ş', 'S')
                .replace('ğ', 'g')
                .replace('Ğ', 'G')
                .replace('ü', 'u')
                .replace('Ü', 'U')
                .replace('ö', 'o')
                .replace('Ö', 'O')
                .replace('ç', 'c')
                .replace('Ç', 'C');
        return s.toUpperCase(Locale.ROOT)
                .replace("&", " ")
                .trim()
                .replaceAll("[\\s-]+", "_");
    }
}
