package com.smartcafe.service;

import com.smartcafe.config.AppProperties;
import com.smartcafe.config.LlmProperties;
import com.smartcafe.entity.MenuItem;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class FallbackLlmClientTest {

    @Mock
    private CloudLlmClient cloud;
    @Mock
    private OllamaLlmClient ollama;
    @Mock
    private LlmPromptBuilder promptBuilder;
    @Mock
    private ReplySafetyGuard replySafetyGuard;

    private FallbackLlmClient client;
    private List<MenuItem> safeItems;

    @BeforeEach
    void setUp() {
        AppProperties appProps = new AppProperties(
                new AppProperties.Jwt("secret-key-012345678901234567890123", 60, "test"),
                "./uploads",
                "Europe/Istanbul",
                new AppProperties.Cors(List.of("*")),
                new AppProperties.TableProps(5, 3),
                new AppProperties.OrderProps(5),
                new AppProperties.Ai("rule-based", 3));
        LlmProperties llmProps = new LlmProperties(6000,
                new LlmProperties.Cloud(true, "http://cloud", "test-key", "test-model", 4000, 300),
                new LlmProperties.Ollama(true, "http://ollama", "test-model", 200));
        client = new FallbackLlmClient(cloud, ollama, promptBuilder, replySafetyGuard, llmProps, appProps);

        when(promptBuilder.systemPrompt()).thenReturn("system");
        when(promptBuilder.userPrompt(anyString(), anyList(), anyList())).thenReturn("user");
        when(promptBuilder.maxRecommendations()).thenReturn(3);
        when(cloud.name()).thenReturn("groq");
        when(cloud.isEnabled()).thenReturn(true);
        when(cloud.trustReplyText()).thenReturn(true);
        when(ollama.name()).thenReturn("ollama");
        when(ollama.isEnabled()).thenReturn(true);
        when(ollama.trustReplyText()).thenReturn(false);
        when(replySafetyGuard.isSafe(anyString(), anyList(), any())).thenReturn(true);

        safeItems = List.of(
                item(5, "Iced Oat Latte", "210.00"),
                item(9, "Lemonade & Mint", "150.00"));
    }

    @Test
    void usesCloudReplyWhenCloudSucceeds() {
        when(cloud.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("Iced Oat Latte öneririm.", List.of(5))));

        LlmClient.LlmResult result = client.recommend("soğuk", List.of("PEANUTS"), safeItems);

        assertThat(result.provider()).isEqualTo("groq");
        assertThat(result.recommendedItemIds()).containsExactly(5);
        assertThat(result.reply()).isEqualTo("Iced Oat Latte öneririm.");
        verify(ollama, never()).generate(anyString(), anyString(), any());
    }

    @Test
    void fallsBackToOllamaWithTemplateWhenCloudFails() {
        when(cloud.generate(anyString(), anyString(), any())).thenReturn(Optional.empty());
        when(ollama.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("", List.of(9, 999))));

        LlmClient.LlmResult result = client.recommend("soğuk", List.of("PEANUTS"), safeItems);

        assertThat(result.provider()).isEqualTo("ollama");
        assertThat(result.recommendedItemIds()).containsExactly(9);
        assertThat(result.reply()).contains("Lemonade & Mint").contains("PEANUTS");
    }

    @Test
    void fallsBackToRuleBasedWhenAllProvidersFail() {
        when(cloud.generate(anyString(), anyString(), any())).thenReturn(Optional.empty());
        when(ollama.generate(anyString(), anyString(), any())).thenReturn(Optional.empty());

        LlmClient.LlmResult result = client.recommend("soğuk", List.of("PEANUTS"), safeItems);

        assertThat(result.provider()).isEqualTo("rule-based");
        assertThat(result.recommendedItemIds()).isNotEmpty().allMatch(id -> id == 5 || id == 9);
    }

    @Test
    void skipsProviderThatReturnsOnlyUnsafeIds() {
        when(cloud.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("Peanut Butter Cookie!", List.of(15))));
        when(ollama.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("", List.of(5))));

        LlmClient.LlmResult result = client.recommend("tatlı", List.of("PEANUTS"), safeItems);

        assertThat(result.provider()).isEqualTo("ollama");
        assertThat(result.recommendedItemIds()).containsExactly(5);
        assertThat(result.reply()).doesNotContain("Peanut");
    }

    @Test
    void replacesUnsafeCloudTextWithTemplate() {
        when(cloud.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply(
                        "Iced Oat Latte veya Peanut Butter Cookie deneyin.", List.of(5))));
        when(replySafetyGuard.isSafe(anyString(), anyList(), any())).thenReturn(false);

        LlmClient.LlmResult result = client.recommend("soğuk", List.of("PEANUTS"), safeItems);

        assertThat(result.provider()).isEqualTo("groq");
        assertThat(result.recommendedItemIds()).containsExactly(5);
        assertThat(result.reply()).contains("Iced Oat Latte").doesNotContain("Peanut Butter Cookie");
    }

    @Test
    void skipsCloudWhenDisabled() {
        when(cloud.isEnabled()).thenReturn(false);
        when(ollama.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("", List.of(5))));

        LlmClient.LlmResult result = client.recommend("soğuk", List.of(), safeItems);

        assertThat(result.provider()).isEqualTo("ollama");
        verify(cloud, never()).generate(anyString(), anyString(), any());
    }

    @Test
    void sendsRelevantShortlistToProvidersWithSmallContext() {
        when(cloud.isEnabled()).thenReturn(false);
        when(ollama.maxContextItems()).thenReturn(1);
        when(ollama.generate(anyString(), anyString(), any()))
                .thenReturn(Optional.of(new LlmResponseParser.ParsedReply("", List.of(5))));

        LlmClient.LlmResult result = client.recommend("iced oat latte", List.of(), safeItems);

        assertThat(result.provider()).isEqualTo("ollama");
        verify(promptBuilder).userPrompt(eq("iced oat latte"), anyList(),
                argThat((List<MenuItem> items) -> items.size() == 1 && items.get(0).getItemId() == 5));
    }

    private static MenuItem item(int id, String name, String price) {
        MenuItem m = new MenuItem();
        m.setItemId(id);
        m.setName(name);
        m.setCategory("Iced Drinks");
        m.setPrice(new BigDecimal(price));
        m.setDescription("");
        m.setIngredients("test");
        return m;
    }
}
