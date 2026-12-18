package com.smartcafe.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartcafe.config.LlmProperties;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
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
public class OllamaLlmClient implements LlmProvider {

    private final LlmProperties llmProperties;
    private final ObjectMapper objectMapper;
    private final LlmResponseParser parser;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(1))
            .build();

    // YENİ: Ollama'yı yalnızca itemIds listesi döndürmeye zorlayan JSON şeması
    // Lightweight retrieval: the 1B model only sees the most relevant items for the question.
    private static final int MAX_CONTEXT_ITEMS = 6;

    private static final Map<String, Object> ITEM_IDS_SCHEMA = Map.of(
            "type", "object",
            "properties", Map.of(
                    "itemIds", Map.of(
                            "type", "array",
                            "items", Map.of("type", "integer"),
                            "minItems", 1,
                            "maxItems", 3)),
            "required", List.of("itemIds"));

    @Override
    public String name() {
        return "ollama";
    }

    @Override
    public boolean isEnabled() {
        return llmProperties.ollama().enabled();
    }

    @Override
    public boolean trustReplyText() {
        return false;
    }

    @Override
    public int maxContextItems() {
        return MAX_CONTEXT_ITEMS;
    }

    @Override
    public Optional<LlmResponseParser.ParsedReply> generate(String systemPrompt, String userPrompt, Duration timeout) {
        if (timeout.isNegative() || timeout.isZero()) {
            return Optional.empty();
        }
        LlmProperties.Ollama cfg = llmProperties.ollama();
        try {
            Map<String, Object> body = Map.of(
                    "model", cfg.model(),
                    "stream", false,
                    "format", ITEM_IDS_SCHEMA, // YENİ: "json" yerine şema
                    "keep_alive", "30m",
                    "options", Map.of("num_predict", cfg.maxTokens(), "temperature", 0.2),
                    "messages", List.of(
                            Map.of("role", "system", "content", systemPrompt),
                            Map.of("role", "user", "content", userPrompt)));

            HttpRequest request = HttpRequest.newBuilder(URI.create(cfg.baseUrl() + "/api/chat"))
                    .timeout(timeout)
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(objectMapper.writeValueAsString(body)))
                    .build();

            HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                log.warn("Ollama HTTP {} döndü", response.statusCode());
                return Optional.empty();
            }

            String content = objectMapper.readTree(response.body())
                    .path("message").path("content").asText("");
            return parser.parse(content);

        } catch (HttpTimeoutException e) {
            log.warn("Ollama {} ms içinde cevap vermedi", timeout.toMillis());
            return Optional.empty();
        } catch (IOException e) {
            log.warn("Ollama'ya bağlanılamadı: {}", e.getMessage());
            return Optional.empty();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        }
    }

    @EventListener(ApplicationReadyEvent.class)
    public void warmUp() {
        if (!isEnabled()) {
            return;
        }
        Thread warmUpThread = new Thread(() -> {
            try {
                LlmProperties.Ollama cfg = llmProperties.ollama();
                String body = objectMapper.writeValueAsString(Map.of("model", cfg.model(), "keep_alive", "30m"));
                HttpRequest request = HttpRequest.newBuilder(URI.create(cfg.baseUrl() + "/api/generate"))
                        .timeout(Duration.ofSeconds(30))
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(body))
                        .build();
                httpClient.send(request, HttpResponse.BodyHandlers.discarding());
                log.info("Ollama modeli belleğe yüklendi: {}", cfg.model());
            } catch (Exception e) {
                log.warn("Ollama ısınma isteği başarısız (Ollama çalışıyor mu?): {}", e.getMessage());
            }
        }, "ollama-warmup");
        warmUpThread.setDaemon(true);
        warmUpThread.start();
    }
}