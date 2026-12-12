package com.smartcafe.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.regex.Pattern;

@Component
@RequiredArgsConstructor
public class LlmResponseParser {

    public record ParsedReply(String reply, List<Integer> itemIds) {
    }

    private static final Pattern THINK_BLOCK = Pattern.compile("(?s)<think>.*?</think>");

    private final ObjectMapper objectMapper;

    public Optional<ParsedReply> parse(String raw) {
        if (raw == null || raw.isBlank()) {
            return Optional.empty();
        }
        String text = THINK_BLOCK.matcher(raw).replaceAll("");
        int start = text.indexOf('{');
        int end = text.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return Optional.empty();
        }
        try {
            JsonNode root = objectMapper.readTree(text.substring(start, end + 1));
            String reply = root.path("reply").asText("").trim();
            List<Integer> ids = new ArrayList<>();
            for (JsonNode node : root.path("itemIds")) {
                if (node.canConvertToInt()) {
                    ids.add(node.asInt());
                } else if (node.isTextual() && node.asText().trim().matches("\\d+")) {
                    ids.add(Integer.parseInt(node.asText().trim()));
                }
            }
            return Optional.of(new ParsedReply(reply, ids));
        } catch (JsonProcessingException e) {
            return Optional.empty();
        }
    }
}