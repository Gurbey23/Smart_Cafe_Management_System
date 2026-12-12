package com.smartcafe.controller;

import com.smartcafe.dto.ai.AiChatHistoryItem;
import com.smartcafe.dto.ai.AiRecommendRequest;
import com.smartcafe.dto.ai.AiRecommendResponse;
import com.smartcafe.service.AiAssistantService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/ai")
@RequiredArgsConstructor
@Validated
@Tag(name = "AI Menu Assistant", description = "Allergen-safe menu recommendation contract")
public class AiController {

    private final AiAssistantService aiAssistantService;

    @PostMapping("/recommend")
    @Operation(summary = "Generate allergen-safe menu recommendations and log the interaction")
    public ResponseEntity<AiRecommendResponse> recommend(@Valid @RequestBody AiRecommendRequest request) {
        return ResponseEntity.ok(aiAssistantService.recommend(request));
    }

    @GetMapping("/history")
    @Operation(summary = "Get AI chat history for a table and guest session")
    public ResponseEntity<List<AiChatHistoryItem>> history(
            @RequestParam @NotNull Integer tableId,
            @RequestParam @NotBlank String guestSessionId) {
        return ResponseEntity.ok(aiAssistantService.getHistory(tableId, guestSessionId));
    }
}
