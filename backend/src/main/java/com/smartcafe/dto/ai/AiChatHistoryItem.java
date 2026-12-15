package com.smartcafe.dto.ai;

import com.smartcafe.entity.AiChatLog;

import java.time.Instant;
import java.util.List;

public record AiChatHistoryItem(
        Integer logId,
        Integer tableId,
        String guestSessionId,
        List<String> selectedAllergens,
        String userQuery,
        String aiResponse,
        boolean allergenChecked,
        Instant createdAt
) {
    public static AiChatHistoryItem from(AiChatLog log) {
        return new AiChatHistoryItem(log.getLogId(),
                log.getTable() == null ? null : log.getTable().getTableId(),
                log.getGuestSessionId(), List.copyOf(log.getSelectedAllergens()), log.getUserQuery(),
                log.getAiResponse(), log.isAllergenChecked(), log.getCreatedAt());
    }
}
