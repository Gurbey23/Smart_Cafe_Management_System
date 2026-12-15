package com.smartcafe.service;

import com.smartcafe.entity.MenuItem;

import java.util.List;

/**
 * Pluggable LLM contract for the AI menu assistant.
 * Birce can replace/extend the default {@link RuleBasedLlmClient} with Cloud LLM / Ollama implementations.
 */
public interface LlmClient {

    record LlmResult(
            String reply,
            List<Integer> recommendedItemIds,
            String provider
    ) {
    }

    LlmResult recommend(String userQuery, List<String> selectedAllergens, List<MenuItem> safeItems);
}
