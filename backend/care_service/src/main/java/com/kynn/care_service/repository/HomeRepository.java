package com.kynn.care_service.repository;

import com.kynn.care_service.entity.Home;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface HomeRepository extends JpaRepository<Home, UUID> {

    Optional<Home> findByElderlyId(UUID elderlyId);

    boolean existsByElderlyId(UUID elderlyId);
}
