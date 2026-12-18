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

    /**
     * Maximum number of menu items to put in this provider's prompt; 0 means the whole safe menu.
     * Small local models choose better (and answer faster) from a short, relevant shortlist.
     */
    default int maxContextItems() {
        return 0;
    }
}