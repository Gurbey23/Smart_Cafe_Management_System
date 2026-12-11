package com.smartcafe.repository;

import com.smartcafe.entity.StaffUser;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface StaffUserRepository extends JpaRepository<StaffUser, Integer> {

    Optional<StaffUser> findByEmailIgnoreCase(String email);
}
