package com.kynn.care_service.dto.response;

import java.util.List;

/** Context người cao tuổi cho service nội bộ: hồ sơ + nhà + danh sách phòng. */
public record ElderlyContextResponse(
        ElderlyResponse elderly,
        HomeResponse home,
        List<RoomResponse> rooms
) {
}
