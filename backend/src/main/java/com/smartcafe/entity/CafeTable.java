package com.smartcafe.entity;

import com.smartcafe.enums.TableStatus;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;

@Entity
@Table(name = "cafe_table")
@Getter
@Setter
@NoArgsConstructor
public class CafeTable {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "table_id")
    private Integer tableId;

    @Column(name = "table_number", nullable = false, unique = true, length = 20)
    private String tableNumber;

    @Column(name = "qr_token", nullable = false, unique = true, length = 100)
    private String qrToken;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "fallback_code", nullable = false, unique = true, length = 4, columnDefinition = "bpchar(4)")
    private String fallbackCode;

    @Column(name = "capacity", nullable = false)
    private Integer capacity;

    @Enumerated(EnumType.STRING)
    @JdbcTypeCode(SqlTypes.NAMED_ENUM)
    @Column(name = "status", nullable = false, columnDefinition = "table_status")
    private TableStatus status = TableStatus.VACANT;

    @Column(name = "zone", nullable = false, length = 60)
    private String zone;

    @Column(name = "is_active", nullable = false)
    private boolean active = true;

    @Column(name = "qr_rotated_at", nullable = false, columnDefinition = "timestamptz")
    private Instant qrRotatedAt;

    @Column(name = "session_expires_at", columnDefinition = "timestamptz")
    private Instant sessionExpiresAt;

    @Column(name = "session_extended", nullable = false)
    private boolean sessionExtended;

    @Column(name = "waiter_alert_sent", nullable = false)
    private boolean waiterAlertSent;

    @Column(name = "updated_at", nullable = false, columnDefinition = "timestamptz")
    private Instant updatedAt;
}
