#pragma once

#include <stdbool.h>
#include <stdint.h>

#include "csi_types.h"

typedef struct {
    uint8_t amp[CSI_WINDOW_PACKETS][CSI_MODEL_SUBCARRIERS];
    uint8_t raw[CSI_WINDOW_PACKETS][CSI_MODEL_SUBCARRIERS];
    uint16_t head;
    uint16_t count;
    uint16_t subcarriers;
} csi_window_t;

typedef void (*csi_amplitude_calibrator_t)(float *amplitudes, uint16_t count);

#ifdef __cplusplus
extern "C" {
#endif

void csi_window_init(csi_window_t *w);
uint16_t csi_pkt_amplitude(const csi_pkt_t *pkt, float *out, uint16_t max_subcarriers);
void csi_window_set_calibrator(csi_amplitude_calibrator_t calibrator);
bool csi_window_push(csi_window_t *w, const csi_pkt_t *pkt);
bool csi_window_ready(const csi_window_t *w);
void csi_window_copy(const csi_window_t *w, uint8_t *out);
float csi_window_motion(const csi_window_t *w);

#ifdef __cplusplus
}
#endif
