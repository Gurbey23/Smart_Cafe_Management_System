package com.smartcafe.dto.ai;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

public record AiRecommendRequest(
        @NotNull Integer tableId,
        @NotBlank @Size(max = 64) String guestSessionId,
        @NotBlank @Size(max = 500) String query,
        /* allergen badge codes (e.g. DAIRY, GLUTEN) or allergen names */
        List<@NotBlank String> selectedAllergens
) {
}
