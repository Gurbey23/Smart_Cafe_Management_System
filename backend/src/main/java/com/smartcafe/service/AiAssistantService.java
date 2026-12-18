package com.smartcafe.service;

import com.smartcafe.dto.ai.AiChatHistoryItem;
import com.smartcafe.dto.ai.AiRecommendRequest;
import com.smartcafe.dto.ai.AiRecommendResponse;
import com.smartcafe.entity.AiChatLog;
import com.smartcafe.entity.CafeTable;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.exception.ResourceNotFoundException;
import com.smartcafe.repository.AiChatLogRepository;
import com.smartcafe.repository.CafeTableRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class AiAssistantService {

    private final CafeTableRepository cafeTableRepository;
    private final AiChatLogRepository aiChatLogRepository;
    private final AllergenSafetyFilter allergenSafetyFilter;
    private final AllergenMentionDetector allergenMentionDetector;
    private final LlmClient llmClient;
    private final Clock clock;

    @Transactional
    public AiRecommendResponse recommend(AiRecommendRequest request) {
        CafeTable table = cafeTableRepository.findById(request.tableId())
                .orElseThrow(() -> new ResourceNotFoundException("Table not found: " + request.tableId()));

        List<String> requestedAllergens = new ArrayList<>();
        if (request.selectedAllergens() != null) {
            requestedAllergens.addAll(request.selectedAllergens());
        }
        requestedAllergens.addAll(allergenMentionDetector.detect(request.query()));
        List<String> normalizedAllergens = allergenSafetyFilter.normalizeAllergens(requestedAllergens);
        List<MenuItem> safeItems = allergenSafetyFilter.filterSafeOrderableItems(normalizedAllergens);

        Map<Integer, MenuItem> safeById = safeItems.stream()
                .collect(Collectors.toMap(MenuItem::getItemId, Function.identity()));

        LlmClient.LlmResult llmResult = llmClient.recommend(request.query().trim(), normalizedAllergens, safeItems);

        // Hard safety guard: never return any itemId outside the deterministic safeItems set.
        List<Integer> verifiedIds = llmResult.recommendedItemIds() == null
                ? List.of()
                : new LinkedHashSet<>(llmResult.recommendedItemIds()).stream()
                        .filter(safeById::containsKey)
                        .toList();

        List<AiRecommendResponse.RecommendedItem> recommendedItems = verifiedIds.stream()
                .map(safeById::get)
                .map(m -> new AiRecommendResponse.RecommendedItem(
                        m.getItemId(),
                        m.getName(),
                        m.getCategory(),
                        m.getPrice(),
                        m.getCalories(),
                        m.getImageUrl()))
                .toList();

        AiChatLog log = new AiChatLog();
        log.setTable(table);
        log.setGuestSessionId(request.guestSessionId().trim());
        log.setSelectedAllergens(normalizedAllergens);
        log.setUserQuery(request.query().trim());
        log.setAiResponse(llmResult.reply());
        log.setAllergenChecked(true);
        log.setCreatedAt(clock.instant());
        log = aiChatLogRepository.saveAndFlush(log);

        return new AiRecommendResponse(
                log.getLogId(),
                llmResult.reply(),
                verifiedIds,
                recommendedItems,
                normalizedAllergens,
                true,
                llmResult.provider(),
                log.getCreatedAt());
    }

    @Transactional(readOnly = true)
    public List<AiChatHistoryItem> getHistory(Integer tableId, String guestSessionId) {
        if (!cafeTableRepository.existsById(tableId)) {
            throw new ResourceNotFoundException("Table not found: " + tableId);
        }
        return aiChatLogRepository
                .findByTableTableIdAndGuestSessionIdOrderByCreatedAtAscLogIdAsc(tableId, guestSessionId.trim())
                .stream()
                .map(AiChatHistoryItem::from)
                .toList();
    }
}
