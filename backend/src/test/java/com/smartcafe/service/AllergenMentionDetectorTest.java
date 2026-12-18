package com.smartcafe.service;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class AllergenMentionDetectorTest {

    private final AllergenMentionDetector detector = new AllergenMentionDetector();

    @Test
    void detectsEnglishPeanutAllergyFromLiveTest() {
        assertThat(detector.detect("i am allergic to peanuts but i wanna eat something like peanut what do you suggest"))
                .containsExactly("PEANUTS");
    }

    @Test
    void detectsTurkishAllergiesIncludingUppercase() {
        assertThat(detector.detect("fıstık alerjim var")).containsExactly("PEANUTS");
        assertThat(detector.detect("Fındığa alerjim var, tatlı önerir misin?")).containsExactly("TREE_NUTS");
        assertThat(detector.detect("FISTIK ALERJİM VAR")).containsExactly("PEANUTS");
    }

    @Test
    void ignoresAllergenWordsWithoutAnAllergyCue() {
        assertThat(detector.detect("I love peanut butter cookies")).isEmpty();
        assertThat(detector.detect("Soğuk kahve veya tatlı önerir misin?")).isEmpty();
        assertThat(detector.detect("croissant or brownie")).isEmpty();
    }

    @Test
    void detectsGlutenFreeAndCeliac() {
        assertThat(detector.detect("Do you have anything gluten-free?")).containsExactly("GLUTEN");
        assertThat(detector.detect("I have celiac disease")).containsExactly("GLUTEN");
    }

    @Test
    void detectsMultipleAllergens() {
        assertThat(detector.detect("I'm allergic to milk and eggs")).containsExactly("DAIRY", "EGGS");
    }

    @Test
    void plantMilkDoesNotTriggerDairy() {
        assertThat(detector.detect("I am allergic to nuts, can I get an oat milk latte?")).containsExactly("TREE_NUTS");
    }

    @Test
    void treatsNegationConservatively() {
        assertThat(detector.detect("I'm not allergic to peanuts")).containsExactly("PEANUTS");
    }

    @Test
    void blankTextReturnsEmpty() {
        assertThat(detector.detect("  ")).isEmpty();
        assertThat(detector.detect(null)).isEmpty();
    }
}
