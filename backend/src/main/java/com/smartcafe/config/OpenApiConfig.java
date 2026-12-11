package com.smartcafe.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    public static final String BEARER = "bearerAuth";

    @Bean
    public OpenAPI smartCafeOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("Smart Café Management System API")
                        .version("1.0.0")
                        .description("""
                                Customer flow (QR table entry, menu, orders, simulated payment, AI assistant) is public and \
                                identified by `guestSessionId`. Staff endpoints (`/api/admin/**`, `/api/barista/**`, \
                                `/api/waiter/**`) require a JWT from `POST /api/auth/login` (Authorize -> Bearer token).""")
                        .contact(new Contact().name("Smart Café Team")))
                .components(new Components().addSecuritySchemes(BEARER, new SecurityScheme()
                        .type(SecurityScheme.Type.HTTP)
                        .scheme("bearer")
                        .bearerFormat("JWT")))
                .addSecurityItem(new SecurityRequirement().addList(BEARER));
    }
}
