package com.smartcafe.dto.menu;

import com.smartcafe.entity.MenuAddOn;

import java.math.BigDecimal;

public record MenuAddOnDto(
        Integer addonId,
        String name,
        String addonGroup,
        BigDecimal extraPrice,
        boolean isAvailable
) {
    public static MenuAddOnDto from(MenuAddOn a) {
        return new MenuAddOnDto(a.getAddonId(), a.getName(), a.getAddonGroup(), a.getExtraPrice(), a.isAvailable());
    }
}
