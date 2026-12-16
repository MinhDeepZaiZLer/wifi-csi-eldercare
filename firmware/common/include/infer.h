#pragma once

#include <stdbool.h>

#include "csi_features.h"
#include "model_wifall_config.h"

typedef struct {
    const char *state;
    bool presence;
    bool fall;
    float fall_score;
    float motion;
    bool model_ok;
    float scores[WIFALL_NUM_CLASSES];
} infer_result_t;

#ifdef __cplusplus
extern "C" {
#endif

bool infer_init(void);
void infer_run(const csi_window_t *w, float motion, infer_result_t *out);

#ifdef __cplusplus
}
#endif
