package com.smartcafe.service;

import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * Detects allergies that the customer states in free text ("I'm allergic to peanuts", "fıstık alerjim var"),
 * so they are enforced by the deterministic allergen filter even when no allergen filter was selected.
 * Deliberately conservative: an allergen keyword only counts when an allergy/avoidance cue is present,
 * and negations ("not allergic") are still treated as allergies, because over-filtering is the safe failure.
 */
@Component
public class AllergenMentionDetector {

    private static final Pattern AVOIDANCE_CUE = Pattern.compile(
            "allerg|alerj|intoleran|celiac|coeliac|çölyak|colyak|can['’]?t eat|cannot eat|can not eat"
                    + "|yiyemiyorum|yiyemem|dokunuyor|\\bfree\\b|-free|s[ıiuü]z\\b");

    private static final Pattern PLANT_MILK = Pattern.compile("(oat|soy|almond|coconut|rice) milk");

    private static final Map<String, Pattern> KEYWORDS = new LinkedHashMap<>();

    static {
        KEYWORDS.put("PEANUTS", Pattern.compile("peanut|f[ıi]st[ıi][kğ]"));
        KEYWORDS.put("TREE_NUTS", Pattern.compile(
                "tree ?nut|\\bnuts?\\b|almond|hazelnut|walnut|cashew|pistachio|pecan"
                        + "|f[ıi]nd[ıi][kğ]|badem|ceviz|kaju|antep|kuruyemi[sş]"));
        KEYWORDS.put("DAIRY", Pattern.compile("dairy|lactose|\\bmilk|cheese|\\bs[üu]t|laktoz|peynir"));
        KEYWORDS.put("GLUTEN", Pattern.compile("gluten|wheat|bu[ğg]day|celiac|coeliac|çölyak|colyak"));
        KEYWORDS.put("SOY", Pattern.compile("\\bsoy|soya"));
        KEYWORDS.put("EGGS", Pattern.compile("\\beggs?\\b|yumurta"));
    }

    public List<String> detect(String text) {
        if (text == null || text.isBlank()) {
            return List.of();
        }
        String lower = text.toLowerCase(Locale.ROOT);
        if (!AVOIDANCE_CUE.matcher(lower).find()) {
            return List.of();
        }
        Set<String> found = new LinkedHashSet<>();
        for (Map.Entry<String, Pattern> entry : KEYWORDS.entrySet()) {
            String haystack = "DAIRY".equals(entry.getKey())
                    ? PLANT_MILK.matcher(lower).replaceAll(" ")
                    : lower;
            if (entry.getValue().matcher(haystack).find()) {
                found.add(entry.getKey());
            }
        }
        return List.copyOf(found);
    }
}
