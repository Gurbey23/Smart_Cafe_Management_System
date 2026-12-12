package com.smartcafe.service;

import com.smartcafe.entity.MenuItem;
import com.smartcafe.repository.MenuItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Locale;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class ReplySafetyGuard {

    private final MenuItemRepository menuItemRepository;
    private final AllergenSafetyFilter allergenSafetyFilter;

    public boolean isSafe(String reply, List<String> selectedAllergens, Set<Integer> safeItemIds) {
        if (reply == null || reply.isBlank()) {
            return false;
        }
        if (allergenSafetyFilter.containsAnyAllergenKeyword(reply, selectedAllergens)) {
            return false;
        }
        String lowerReply = reply.toLowerCase(Locale.ROOT);
        for (MenuItem item : menuItemRepository.findAll()) {
            boolean mentioned = lowerReply.contains(item.getName().toLowerCase(Locale.ROOT));
            if (mentioned && !safeItemIds.contains(item.getItemId())) {
                return false;
            }
        }
        return true;
    }
}