package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.entity.MenuItem;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.stereotype.Component;

import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.stream.Collectors;

/**
 * Default deterministic rule-based {@link LlmClient} implementation.
 * Any {@code @Primary} Cloud LLM / Ollama bean added later seamlessly takes precedence.
 */
@Component
@ConditionalOnMissingBean(name = "primaryLlmClient")
@RequiredArgsConstructor
public class RuleBasedLlmClient implements LlmClient {

    private final AppProperties props;

    @Override
    public LlmResult recommend(String userQuery, List<String> selectedAllergens, List<MenuItem> safeItems) {
        String provider = props.ai() != null && props.ai().provider() != null
                ? props.ai().provider()
                : "rule-based";

        if (safeItems.isEmpty()) {
            String msg = selectedAllergens.isEmpty()
                    ? "No matching items are currently available in stock."
                    : "No in-stock items match your allergen filters (" + String.join(", ", selectedAllergens) + ").";
            return new LlmResult(msg, List.of(), provider);
        }

        int limit = props.ai() != null && props.ai().maxRecommendations() > 0
                ? props.ai().maxRecommendations()
                : 3;

        List<MenuItem> top = rankByRelevance(userQuery, safeItems).stream()
                .limit(limit)
                .toList();

        List<Integer> ids = top.stream().map(MenuItem::getItemId).toList();
        String itemList = top.stream()
                .map(i -> i.getName() + " (" + i.getPrice() + " TRY)")
                .collect(Collectors.joining(", "));

        String allergenPrefix = selectedAllergens.isEmpty()
                ? "Recommended menu items for you: "
                : "Allergen-safe recommendations (excluding " + String.join(", ", selectedAllergens) + "): ";

        return new LlmResult(allergenPrefix + itemList + ".", ids, provider);
    }

    /**
     * Orders items by keyword relevance to the query (most relevant first, ties by item id).
     * Also reused as a lightweight retrieval step that shortlists the menu for small local LLMs.
     */
    public List<MenuItem> rankByRelevance(String userQuery, List<MenuItem> items) {
        String q = userQuery == null ? "" : userQuery.toLowerCase(Locale.ROOT);
        return items.stream()
                .sorted(Comparator
                        .<MenuItem>comparingInt(item -> scoreItem(item, q)).reversed()
                        .thenComparing(MenuItem::getItemId))
                .toList();
    }

    private int scoreItem(MenuItem item, String query) {
        int score = 0;
        String name = item.getName().toLowerCase(Locale.ROOT);
        String cat = item.getCategory().toLowerCase(Locale.ROOT);
        String text = (name + " " + cat + " " + item.getDescription() + " " + item.getIngredients())
                .toLowerCase(Locale.ROOT);

        if (containsAny(query, "iced", "cold", "soğuk", "soguk", "serin", "buzlu") && cat.contains("iced")) {
            score += 20;
        }
        if (containsAny(query, "hot", "sıcak", "sicak", "warm") && cat.contains("hot")) {
            score += 20;
        }
        if (containsAny(query, "coffee", "kahve", "espresso", "latte", "kafein", "caffeine")
                && (cat.contains("coffee") || text.contains("espresso"))) {
            score += 15;
        }
        if (containsAny(query, "dessert", "sweet", "tatlı", "tatli", "cake", "brownie", "cookie", "pudding")
                && (cat.contains("dessert") || cat.contains("bakery"))) {
            score += 18;
        }
        if (containsAny(query, "savory", "snack", "sandwich", "toast", "wrap", "tuzlu", "atıştırmalık", "aç")
                && cat.contains("savory")) {
            score += 18;
        }
        if (containsAny(query, "vegan", "plant", "oat", "soy", "yulaf", "soya", "bitkisel")
                && (text.contains("oat") || text.contains("soy") || text.contains("coconut"))) {
            score += 14;
        }
        if (containsAny(query, "light", "low", "diet", "kalori", "hafif") && item.getCalories() <= 160) {
            score += 12;
        }
        if (containsAny(query, "matcha", "tea", "çay") && text.contains("matcha")) {
            score += 20;
        }
        if (containsAny(query, "chocolate", "çikolata", "cikolata", "brownie") && text.contains("chocolate")) {
            score += 15;
        }

        // Direct token match
        for (String token : query.split("\\s+")) {
            if (token.length() >= 3 && text.contains(token)) {
                score += 5;
            }
        }
        return score;
    }

    private static boolean containsAny(String text, String... terms) {
        for (String term : terms) {
            if (text.contains(term)) {
                return true;
            }
        }
        return false;
    }
}
