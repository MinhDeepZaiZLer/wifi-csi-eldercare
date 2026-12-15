package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.request.ElderlyRequest;
import com.kynn.care_service.dto.response.ElderlyResponse;
import com.kynn.care_service.entity.CareRelationship;
import com.kynn.care_service.entity.ElderlyProfile;
import com.kynn.care_service.repository.CareRelationshipRepository;
import com.kynn.care_service.repository.ElderlyProfileRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ElderlyService {

    private static final String STATUS_ACTIVE = "ACTIVE";
    private static final String PERMISSION_OWNER = "OWNER";

    private final ElderlyProfileRepository elderlyRepository;
    private final CareRelationshipRepository careRelationshipRepository;

    @Transactional
    public ElderlyResponse create(ElderlyRequest request, UUID currentUserId) {
        ElderlyProfile profile = ElderlyProfile.builder()
                .fullName(request.fullName())
                .dateOfBirth(request.dateOfBirth())
                .gender(request.gender())
                .phone(request.phone())
                .notes(request.notes())
                .status(STATUS_ACTIVE)
                .build();
        profile = elderlyRepository.save(profile);

        // Nếu có user đang đăng nhập, tự gán quan hệ OWNER để hồ sơ hiển thị trong danh sách của họ.
        if (currentUserId != null) {
            careRelationshipRepository.save(CareRelationship.builder()
                    .userId(currentUserId)
                    .elderlyId(profile.getId())
                    .relationshipType(PERMISSION_OWNER)
                    .permission(PERMISSION_OWNER)
                    .status(STATUS_ACTIVE)
                    .build());
        }
        return ElderlyResponse.from(profile);
    }

    /** Danh sách: nếu có userId thì chỉ lấy các hồ sơ user đang theo dõi. */
    @Transactional(readOnly = true)
    public List<ElderlyResponse> list(UUID userId) {
        if (userId == null) {
            return elderlyRepository.findAllByOrderByCreatedAtDesc().stream().map(ElderlyResponse::from).toList();
        }
        return listForUser(userId);
    }

    /** Danh sách hồ sơ mà user theo dõi (yêu cầu có userId). */
    @Transactional(readOnly = true)
    public List<ElderlyResponse> listForUser(UUID userId) {
        if (userId == null) {
            return List.of();
        }
        List<UUID> ids = careRelationshipRepository.findByUserIdAndStatus(userId, STATUS_ACTIVE).stream()
                .map(CareRelationship::getElderlyId)
                .distinct()
                .toList();
        if (ids.isEmpty()) {
            return List.of();
        }
        return elderlyRepository.findByIdInOrderByCreatedAtDesc(ids).stream().map(ElderlyResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public ElderlyProfile getEntity(UUID id) {
        return elderlyRepository.findById(id)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + id));
    }

    @Transactional(readOnly = true)
    public ElderlyResponse get(UUID id) {
        return ElderlyResponse.from(getEntity(id));
    }

    @Transactional
    public ElderlyResponse update(UUID id, ElderlyRequest request) {
        ElderlyProfile profile = getEntity(id);
        profile.setFullName(request.fullName());
        profile.setDateOfBirth(request.dateOfBirth());
        profile.setGender(request.gender());
        profile.setPhone(request.phone());
        profile.setNotes(request.notes());
        return ElderlyResponse.from(elderlyRepository.save(profile));
    }

    @Transactional
    public void delete(UUID id) {
        ElderlyProfile profile = getEntity(id);
        elderlyRepository.delete(profile);
    }
}
