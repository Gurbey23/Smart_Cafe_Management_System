package com.smartcafe.enums;

/** Mirrors the PostgreSQL native ENUM {@code staff_role}. */
public enum StaffRole {
    MANAGER,
    BARISTA,
    WAITER;

    public String authority() {
        return "ROLE_" + name();
    }
}
