package com.smartcafe.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "allergen")
@Getter
@Setter
@NoArgsConstructor
public class Allergen {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "allergen_id")
    private Integer allergenId;

    @Column(name = "name", nullable = false, unique = true, length = 80)
    private String name;

    @Column(name = "badge_code", nullable = false, unique = true, length = 30)
    private String badgeCode;

    @Column(name = "severity_note", length = 255)
    private String severityNote;
}
