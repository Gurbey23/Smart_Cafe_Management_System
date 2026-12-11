package com.smartcafe.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

/** Typed view of the {@code app.*} configuration block. */
@ConfigurationProperties(prefix = "app")
public record AppProperties(
        Jwt jwt,
        String uploadDir,
        String businessTimezone,
        Cors cors,
        TableProps table,
        OrderProps order,
        Ai ai
) {
    public record Jwt(String secret, long expirationMinutes, String issuer) {
    }

    public record Cors(List<String> allowedOriginPatterns) {
    }

    public record TableProps(long sessionMinutes, long extensionMinutes) {
    }

    public record OrderProps(long reviewMinutes) {
    }

    public record Ai(String provider, int maxRecommendations) {
    }
}
