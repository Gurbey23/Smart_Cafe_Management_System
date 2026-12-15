package com.smartcafe.dto.auth;

import com.smartcafe.enums.StaffRole;

import java.time.Instant;

public record LoginResponse(
        String accessToken,
        String tokenType,
        Instant expiresAt,
        Integer userId,
        String fullName,
        String email,
        StaffRole role
) {
}
