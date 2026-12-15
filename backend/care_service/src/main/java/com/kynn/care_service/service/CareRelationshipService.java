package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.ConflictException;
import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.request.CareRelationshipRequest;
import com.kynn.care_service.dto.response.CareRelationshipResponse;
import com.kynn.care_service.dto.response.CaregiverInfoResponse;
import com.kynn.care_service.entity.CareRelationship;
import com.kynn.care_service.repository.CareRelationshipRepository;
import com.kynn.care_service.repository.ElderlyProfileRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class CareRelationshipService {

    private static final String STATUS_ACTIVE = "ACTIVE";
    private static final String PERMISSION_DEFAULT = "VIEWER";

    private final CareRelationshipRepository careRelationshipRepository;
    private final ElderlyProfileRepository elderlyProfileRepository;

    @Transactional
    public CareRelationshipResponse add(UUID elderlyId, CareRelationshipRequest request) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        if (careRelationshipRepository.existsByUserIdAndElderlyId(request.userId(), elderlyId)) {
            throw new ConflictException("Care relationship already exists for user " + request.userId());
        }
        CareRelationship relationship = CareRelationship.builder()
                .userId(request.userId())
                .elderlyId(elderlyId)
                .relationshipType(request.relationshipType())
                .permission(request.permission() != null ? request.permission() : PERMISSION_DEFAULT)
                .status(STATUS_ACTIVE)
                .build();
        return CareRelationshipResponse.from(careRelationshipRepository.save(relationship));
    }

    @Transactional(readOnly = true)
    public List<CareRelationshipResponse> listActiveByElderly(UUID elderlyId) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        return careRelationshipRepository.findByElderlyIdAndStatus(elderlyId, STATUS_ACTIVE).stream()
                .map(CareRelationshipResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<CaregiverInfoResponse> listCaregiverInfo(UUID elderlyId) {
        return careRelationshipRepository.findByElderlyIdAndStatus(elderlyId, STATUS_ACTIVE).stream()
                .map(CaregiverInfoResponse::from)
                .toList();
    }
}
