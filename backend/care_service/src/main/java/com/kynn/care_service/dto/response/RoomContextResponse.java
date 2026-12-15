package com.kynn.care_service.dto.response;

/** Context phòng cho service nội bộ: phòng + nhà + người cao tuổi. */
public record RoomContextResponse(
        RoomResponse room,
        HomeResponse home,
        ElderlyResponse elderly
) {
}
