package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.config.LlmProperties;
import com.smartcafe.entity.MenuItem;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Primary
@Component("primaryLlmClient")
public class FallbackLlmClient implements LlmClient {

    private final List<LlmProvider> providers;
    private final LlmPromptBuilder promptBuilder;
    private final ReplySafetyGuard replySafetyGuard;
    private final LlmProperties llmProperties;
    private final RuleBasedLlmClient ruleBased;

    public FallbackLlmClient(CloudLlmClient cloud,
                             OllamaLlmClient ollama,
                             LlmPromptBuilder promptBuilder,
                             ReplySafetyGuard replySafetyGuard,
                             LlmProperties llmProperties,
                             AppProperties appProperties) {
        this.providers = List.of(cloud, ollama);
        this.promptBuilder = promptBuilder;
        this.replySafetyGuard = replySafetyGuard;
        this.llmProperties = llmProperties;
        this.ruleBased = new RuleBasedLlmClient(appProperties);
    }

    @Override
    public LlmResult recommend(String userQuery, List<String> selectedAllergens, List<MenuItem> safeItems) {
        if (safeItems.isEmpty()) {
            return ruleBased.recommend(userQuery, selectedAllergens, safeItems);
        }

        String systemPrompt = promptBuilder.systemPrompt();
        String fullUserPrompt = promptBuilder.userPrompt(userQuery, selectedAllergens, safeItems);
        Map<Integer, MenuItem> safeById = safeItems.stream()
                .collect(Collectors.toMap(MenuItem::getItemId, Function.identity()));
        long deadline = System.nanoTime() + Duration.ofMillis(llmProperties.totalBudgetMs()).toNanos();

        for (LlmProvider provider : providers) {
            if (!provider.isEnabled()) {
                continue;
            }
            Duration remaining = Duration.ofNanos(deadline - System.nanoTime());
            if (remaining.toMillis() < 300) {
                log.warn("LLM süre bütçesi doldu, rule-based yanıta geçiliyor");
                break;
            }

            String userPrompt = fullUserPrompt;
            int contextLimit = provider.maxContextItems();
            if (contextLimit > 0 && contextLimit < safeItems.size()) {
                List<MenuItem> shortlist = ruleBased.rankByRelevance(userQuery, safeItems).stream()
                        .limit(contextLimit)
                        .toList();
                userPrompt = promptBuilder.userPrompt(userQuery, selectedAllergens, shortlist);
            }

            long start = System.nanoTime();
            Optional<LlmResponseParser.ParsedReply> parsed = provider.generate(systemPrompt, userPrompt, remaining);
            long tookMs = Duration.ofNanos(System.nanoTime() - start).toMillis();
            if (parsed.isEmpty()) {
                log.info("{} yanıt veremedi ({} ms), sıradaki sağlayıcıya geçiliyor", provider.name(), tookMs);
                continue;
            }

            List<Integer> verifiedIds = parsed.get().itemIds().stream()
                    .filter(safeById::containsKey)
                    .distinct()
                    .limit(promptBuilder.maxRecommendations())
                    .toList();
            if (verifiedIds.isEmpty()) {
                log.info("{} geçerli ürün ID'si döndürmedi, sıradaki sağlayıcıya geçiliyor", provider.name());
                continue;
            }

            String reply = parsed.get().reply();
            boolean useModelText = provider.trustReplyText()
                    && replySafetyGuard.isSafe(reply, selectedAllergens, safeById.keySet());
            if (!useModelText) {
                reply = templateReply(verifiedIds, safeById, selectedAllergens);
            }

            log.info("{} ile yanıt üretildi ({} ms, model metni kullanıldı: {})", provider.name(), tookMs, useModelText);
            return new LlmResult(reply, verifiedIds, provider.name());
        }

        return ruleBased.recommend(userQuery, selectedAllergens, safeItems);
    }

    private String templateReply(List<Integer> ids, Map<Integer, MenuItem> safeById, List<String> allergens) {
        String items = ids.stream()
                .map(safeById::get)
                .map(m -> m.getName() + " (" + m.getPrice() + " TRY)")
                .collect(Collectors.joining(", "));
        return allergens.isEmpty()
                ? "Recommended menu items for you: " + items + "."
                : "Allergen-safe recommendations (excluding " + String.join(", ", allergens) + "): " + items + ".";
    }
}
