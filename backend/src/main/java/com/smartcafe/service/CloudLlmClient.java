package com.smartcafe.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartcafe.config.LlmProperties;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Slf4j
@Component
@RequiredArgsConstructor
public class CloudLlmClient implements LlmProvider {

    private final LlmProperties llmProperties;
    private final ObjectMapper objectMapper;
    private final LlmResponseParser parser;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(2))
            .build();

    @Override
    public String name() {
        return "groq";
    }

    @Override
    public boolean isEnabled() {
        return llmProperties.cloud().isConfigured();
    }

    @Override
    public Optional<LlmResponseParser.ParsedReply> generate(String systemPrompt, String userPrompt, Duration timeout) {
        LlmProperties.Cloud cfg = llmProperties.cloud();
        Duration limit = Duration.ofMillis(cfg.timeoutMs());
        Duration effective = timeout.compareTo(limit) < 0 ? timeout : limit;
        if (effective.isNegative() || effective.isZero()) {
            return Optional.empty();
        }

        try {
            Map<String, Object> body = Map.of(
                    "model", cfg.model(),
                    "max_tokens", cfg.maxTokens(),
                    "temperature", 0.3,
                    "messages", List.of(
                            Map.of("role", "system", "content", systemPrompt),
                            Map.of("role", "user", "content", userPrompt)));

            HttpRequest request = HttpRequest.newBuilder(URI.create(cfg.baseUrl() + "/chat/completions"))
                    .timeout(effective)
                    .header("Content-Type", "application/json")
                    .header("Authorization", "Bearer " + cfg.apiKey())
                    .POST(HttpRequest.BodyPublishers.ofString(objectMapper.writeValueAsString(body)))
                    .build();

            HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                log.warn("Cloud LLM HTTP {} döndü (429 = kota aşımı)", response.statusCode());
                return Optional.empty();
            }

            String content = objectMapper.readTree(response.body())
                    .path("choices").path(0).path("message").path("content").asText("");
            return parser.parse(content);

        } catch (HttpTimeoutException e) {
            log.warn("Cloud LLM {} ms içinde cevap vermedi", effective.toMillis());
            return Optional.empty();
        } catch (IOException e) {
            log.warn("Cloud LLM bağlantı hatası: {}", e.getMessage());
            return Optional.empty();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        }
    }
}