package com.smartcafe.service;

import com.smartcafe.entity.MenuItem;
import com.smartcafe.repository.MenuItemRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;

import java.util.List;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class ReplySafetyGuardTest {

    @Mock
    private MenuItemRepository menuItemRepository;

    private ReplySafetyGuard guard;

    @BeforeEach
    void setUp() {
        guard = new ReplySafetyGuard(menuItemRepository, new AllergenSafetyFilter(menuItemRepository));
        when(menuItemRepository.findAll()).thenReturn(List.of(
                item(5, "Iced Oat Latte"),
                item(15, "Peanut Butter Cookie"),
                item(17, "Hazelnut Brownie")));
    }

    @Test
    void safeReplyMentioningOnlySafeItemsPasses() {
        assertThat(guard.isSafe("Iced Oat Latte (210.00 TL) harika olur!", List.of("PEANUTS"), Set.of(5))).isTrue();
    }

    @Test
    void replyMentioningUnsafeMenuItemIsRejected() {
        assertThat(guard.isSafe("Peanut Butter Cookie de deneyebilirsiniz.", List.of(), Set.of(5))).isFalse();
    }

    @Test
    void peanutKeywordIsRejectedWhenPeanutsSelected() {
        assertThat(guard.isSafe("Yanına biraz peanut sos ekleyebiliriz.", List.of("PEANUTS"), Set.of(5))).isFalse();
    }

    @Test
    void treeNutsAndPeanutsAreSeparated() {
        String reply = "Iced Oat Latte, almond milk ile de olur.";
        assertThat(guard.isSafe(reply, List.of("TREE_NUTS"), Set.of(5))).isFalse();
        assertThat(guard.isSafe(reply, List.of("PEANUTS"), Set.of(5))).isTrue();
    }

    @Test
    void plantMilkIsNotTreatedAsDairy() {
        assertThat(guard.isSafe("Iced Oat Latte oat milk ile hazırlanır.", List.of("DAIRY"), Set.of(5))).isTrue();
    }

    @Test
    void blankReplyIsRejected() {
        assertThat(guard.isSafe("   ", List.of(), Set.of(5))).isFalse();
    }

    private static MenuItem item(int id, String name) {
        MenuItem m = new MenuItem();
        m.setItemId(id);
        m.setName(name);
        return m;
    }
}
