#pragma once

#include <stdbool.h>

#include "csi_types.h"
#include "infer.h"

bool tb_client_start(void);
bool tb_client_is_connected(void);
void tb_client_publish_telemetry(const csi_features_t *f, const infer_result_t *r);
void tb_client_publish_fall(const infer_result_t *r);

typedef void (*tb_rpc_handler_t)(const char *method, const char *params, char *resp, size_t resp_sz);
bool tb_client_subscribe_rpc(tb_rpc_handler_t handler);
bool tb_client_publish_rpc_response(const char *request_id, bool success, const char *json);
bool tb_client_publish_telemetry_json(const char *json);
