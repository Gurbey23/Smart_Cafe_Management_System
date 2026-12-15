package com.smartcafe.enums;

/** Mirrors the PostgreSQL native ENUM {@code order_status}. */
public enum OrderStatus {
    UNDER_REVIEW,
    PAID,
    PREPARING,
    READY,
    SERVED,
    CANCELLED,
    EXPIRED
}
