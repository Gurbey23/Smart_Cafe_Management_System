package com.smartcafe.service;

import java.time.Duration;
import java.util.Optional;

public interface LlmProvider {

    String name();

    boolean isEnabled();

    Optional<LlmResponseParser.ParsedReply> generate(String systemPrompt, String userPrompt, Duration timeout);

    default boolean trustReplyText() {
        return true;
    }
}