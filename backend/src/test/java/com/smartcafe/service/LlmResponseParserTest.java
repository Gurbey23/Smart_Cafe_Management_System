package com.smartcafe.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;

class LlmResponseParserTest {

    private final LlmResponseParser parser = new LlmResponseParser(new ObjectMapper());

    @Test
    void parsesPlainJson() {
        Optional<LlmResponseParser.ParsedReply> result =
                parser.parse("{\"reply\":\"Merhaba\",\"itemIds\":[5,9]}");

        assertThat(result).isPresent();
        assertThat(result.get().reply()).isEqualTo("Merhaba");
        assertThat(result.get().itemIds()).containsExactly(5, 9);
    }

    @Test
    void stripsThinkBlockCodeFenceAndAcceptsStringIds() {
        String raw = "<think>önce {düşünelim}</think>\n```json\n{\"reply\":\"Tamam\",\"itemIds\":[\"5\", 7]}\n```";

        Optional<LlmResponseParser.ParsedReply> result = parser.parse(raw);

        assertThat(result).isPresent();
        assertThat(result.get().reply()).isEqualTo("Tamam");
        assertThat(result.get().itemIds()).containsExactly(5, 7);
    }

    @Test
    void missingReplyStillReturnsIds() {
        Optional<LlmResponseParser.ParsedReply> result = parser.parse("{\"itemIds\":[3]}");

        assertThat(result).isPresent();
        assertThat(result.get().reply()).isEmpty();
        assertThat(result.get().itemIds()).containsExactly(3);
    }

    @Test
    void invalidJsonReturnsEmpty() {
        assertThat(parser.parse("{\"reply\": }")).isEmpty();
        assertThat(parser.parse("JSON yok burada")).isEmpty();
    }

    @Test
    void blankOrNullReturnsEmpty() {
        assertThat(parser.parse("   ")).isEmpty();
        assertThat(parser.parse(null)).isEmpty();
    }
}
