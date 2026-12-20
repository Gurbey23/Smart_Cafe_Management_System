package com.smartcafe.dto.table;

import com.smartcafe.enums.TableStatus;
import jakarta.validation.constraints.NotNull;

public record TableStatusUpdateRequest(
        @NotNull(message = "status is required")
        TableStatus status,
        Boolean force
) {
    public boolean shouldForce() {
        return Boolean.TRUE.equals(force);
    }
}
