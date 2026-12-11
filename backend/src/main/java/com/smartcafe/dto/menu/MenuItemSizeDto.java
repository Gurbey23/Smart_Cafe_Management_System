package com.smartcafe.dto.menu;

import com.smartcafe.entity.MenuItemSize;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;

public record MenuItemSizeDto(
        Integer sizeId,
        @NotBlank @Pattern(regexp = "[SML]", message = "sizeCode S, M veya L olmalıdır") String sizeCode,
        @NotBlank @Size(max = 30) String sizeLabel,
        @DecimalMin("0.00") BigDecimal priceDelta,
        Boolean isDefault
) {
    public static MenuItemSizeDto from(MenuItemSize s) {
        return new MenuItemSizeDto(s.getSizeId(), s.getSizeCode(), s.getSizeLabel(), s.getPriceDelta(), s.isDefaultSize());
    }
}
