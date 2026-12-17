#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include "csi_types.h"

#define ROOM_PROFILE_NAME_MAX 12

void room_profile_init(void);
void room_profile_maybe_start_boot_capture(void);

bool room_profile_capture_start(const char *name, uint32_t duration_ms);
bool room_profile_capture_stop(void);
bool room_profile_is_capturing(void);
void room_profile_feed_packet(const csi_pkt_t *pkt);

bool room_profile_apply(float *amplitudes, uint16_t count);
bool room_profile_select(const char *name);
bool room_profile_auto_select(void);
bool room_profile_delete(const char *name);
void room_profile_list(char *out, size_t out_sz);
void room_profile_status(char *out, size_t out_sz);
