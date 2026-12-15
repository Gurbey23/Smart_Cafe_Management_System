package com.smartcafe.repository;

import com.smartcafe.entity.AiChatLog;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface AiChatLogRepository extends JpaRepository<AiChatLog, Integer> {

    List<AiChatLog> findByTableTableIdAndGuestSessionIdOrderByCreatedAtAscLogIdAsc(Integer tableId, String guestSessionId);
}
