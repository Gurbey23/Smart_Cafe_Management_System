package com.smartcafe.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.ai.llm")
public record LlmProperties(
        @DefaultValue("6000") long totalBudgetMs,
        @DefaultValue Cloud cloud,
        @DefaultValue Ollama ollama
) {

    public record Cloud(
            boolean enabled,
            String baseUrl,
            String apiKey,
            String model,
            @DefaultValue("4000") long timeoutMs,
            @DefaultValue("300") int maxTokens
    ) {
        public boolean isConfigured() {
            return enabled && apiKey != null && !apiKey.isBlank();
        }
    }

    public record Ollama(
            boolean enabled,
            String baseUrl,
            String model,
            @DefaultValue("200") int maxTokens
    ) {
    }
}