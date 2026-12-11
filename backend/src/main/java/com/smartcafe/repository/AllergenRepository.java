package com.smartcafe.repository;

import com.smartcafe.entity.Allergen;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface AllergenRepository extends JpaRepository<Allergen, Integer> {

    Optional<Allergen> findByBadgeCodeIgnoreCase(String badgeCode);

    List<Allergen> findAllByOrderByAllergenIdAsc();
}
