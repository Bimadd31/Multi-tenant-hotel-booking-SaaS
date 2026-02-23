package com.thesis.hotel.tenant.repository;

import com.thesis.hotel.tenant.entity.TenantEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TenantRepository extends JpaRepository<TenantEntity, String> {}
