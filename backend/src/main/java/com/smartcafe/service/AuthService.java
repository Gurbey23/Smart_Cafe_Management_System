package com.smartcafe.service;

import com.smartcafe.dto.auth.LoginRequest;
import com.smartcafe.dto.auth.LoginResponse;
import com.smartcafe.entity.StaffUser;
import com.smartcafe.repository.StaffUserRepository;
import com.smartcafe.security.JwtTokenProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final AuthenticationManager authenticationManager;
    private final StaffUserRepository staffUserRepository;
    private final JwtTokenProvider jwtTokenProvider;
    private final Clock clock;

    @Transactional(readOnly = true)
    public LoginResponse login(LoginRequest request) {
        String email = request.email().trim();
        authenticationManager.authenticate(
                new UsernamePasswordAuthenticationToken(email, request.password()));

        StaffUser user = staffUserRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new BadCredentialsException("E-posta veya şifre hatalı."));

        Instant now = clock.instant();
        String token = jwtTokenProvider.generateToken(user, now);
        Instant expiresAt = jwtTokenProvider.getExpiration(now);

        return new LoginResponse(
                token,
                "Bearer",
                expiresAt,
                user.getUserId(),
                user.getFullName(),
                user.getEmail(),
                user.getRole());
    }
}
