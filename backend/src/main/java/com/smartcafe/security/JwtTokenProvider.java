package com.smartcafe.security;

import com.smartcafe.config.AppProperties;
import com.smartcafe.entity.StaffUser;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.stereotype.Component;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.Optional;

@Component
public class JwtTokenProvider {

    private final AppProperties props;
    private final Clock clock;
    private final SecretKey secretKey;

    public JwtTokenProvider(AppProperties props, Clock clock) {
        this.props = props;
        this.clock = clock;
        this.secretKey = Keys.hmacShaKeyFor(props.jwt().secret().getBytes(StandardCharsets.UTF_8));
    }

    public String generateToken(StaffUser user, Instant issuedAt) {
        Instant expiresAt = getExpiration(issuedAt);
        return Jwts.builder()
                .subject(user.getEmail())
                .issuer(props.jwt().issuer())
                .claim("uid", user.getUserId())
                .claim("role", user.getRole().name())
                .claim("name", user.getFullName())
                .issuedAt(Date.from(issuedAt))
                .expiration(Date.from(expiresAt))
                .signWith(secretKey, Jwts.SIG.HS256)
                .compact();
    }

    public Instant getExpiration(Instant issuedAt) {
        return issuedAt.plus(props.jwt().expirationMinutes(), ChronoUnit.MINUTES);
    }

    public Optional<Claims> parseClaims(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .clock(() -> Date.from(clock.instant()))
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return Optional.of(claims);
        } catch (JwtException | IllegalArgumentException ex) {
            return Optional.empty();
        }
    }
}
