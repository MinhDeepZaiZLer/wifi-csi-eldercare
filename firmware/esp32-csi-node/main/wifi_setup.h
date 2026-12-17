#pragma once

#include <stdbool.h>
#include <stdint.h>

void wifi_setup_init(bool connect_sta);
bool wifi_setup_wait_for_sta_ip(uint32_t timeout_ms);
