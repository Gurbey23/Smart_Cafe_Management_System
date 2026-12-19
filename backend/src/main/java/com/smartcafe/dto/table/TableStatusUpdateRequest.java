package com.smartcafe.dto.table;

import com.smartcafe.enums.TableStatus;
import jakarta.validation.constraints.NotNull;

public record TableStatusUpdateRequest(
        @NotNull(message = "status is required")
        TableStatus status
) {
}
