package com.smartcafe.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "ai_chat_log")
@Getter
@Setter
@NoArgsConstructor
public class AiChatLog {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "log_id")
    private Integer logId;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "table_id")
    private CafeTable table;

    @Column(name = "guest_session_id", length = 64)
    private String guestSessionId;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "selected_allergens", nullable = false, columnDefinition = "jsonb")
    private List<String> selectedAllergens = new ArrayList<>();

    @Column(name = "user_query", nullable = false, columnDefinition = "text")
    private String userQuery;

    @Column(name = "ai_response", nullable = false, columnDefinition = "text")
    private String aiResponse;

    @Column(name = "allergen_checked", nullable = false)
    private boolean allergenChecked;

    @Column(name = "created_at", nullable = false, columnDefinition = "timestamptz")
    private Instant createdAt;
}
