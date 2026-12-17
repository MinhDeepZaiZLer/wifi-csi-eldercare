#include "csi_features.h"

#include <math.h>
#include <string.h>

static const uint8_t k_null_subcarriers[] = {
    0, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37,
};

static bool is_null_subcarrier(uint16_t sc)
{
    for (size_t i = 0; i < sizeof(k_null_subcarriers); i++) {
        if (k_null_subcarriers[i] == sc) {
            return true;
        }
    }
    return false;
}

static csi_amplitude_calibrator_t s_calibrator;

uint16_t csi_pkt_amplitude(const csi_pkt_t *pkt, float *out, uint16_t max_subcarriers)
{
    if (!pkt || !out || pkt->len != CSI_MAX_LEN) {
        return 0;
    }

    const float gain = 1.0f;
    uint16_t k = 0;
    for (uint16_t sc = 0; sc < CSI_MAX_SUBCARRIERS; sc++) {
        if (is_null_subcarrier(sc)) {
            continue;
        }
        const float imag = gain * (float)pkt->buf[2 * sc];
        const float real = gain * (float)pkt->buf[2 * sc + 1];
        if (k >= max_subcarriers) {
            return 0;
        }
        out[k++] = sqrtf(imag * imag + real * real);
    }
    return k;
}

void csi_window_set_calibrator(csi_amplitude_calibrator_t calibrator)
{
    s_calibrator = calibrator;
}

void csi_window_init(csi_window_t *w)
{
    if (!w) {
        return;
    }
    memset(w, 0, sizeof(*w));
}

bool csi_window_push(csi_window_t *w, const csi_pkt_t *pkt)
{
    if (!w || !pkt || pkt->len != CSI_MAX_LEN) {
        return false;
    }

    float amplitudes[CSI_MODEL_SUBCARRIERS];
    const uint16_t count =
        csi_pkt_amplitude(pkt, amplitudes, CSI_MODEL_SUBCARRIERS);
    if (count != CSI_MODEL_SUBCARRIERS) {
        return false;
    }

    for (uint16_t k = 0; k < count; k++) {
        float raw = amplitudes[k];
        if (raw < 0.0f) {
            raw = 0.0f;
        } else if (raw > 255.0f) {
            raw = 255.0f;
        }
        w->raw[w->head][k] = (uint8_t)(raw + 0.5f);
    }

    if (s_calibrator) {
        s_calibrator(amplitudes, count);
    }

    for (uint16_t k = 0; k < count; k++) {
        float amp = amplitudes[k];
        if (amp < 0.0f) {
            amp = 0.0f;
        } else if (amp > 255.0f) {
            amp = 255.0f;
        }
        w->amp[w->head][k] = (uint8_t)(amp + 0.5f);
    }

    w->head = (w->head + 1) % CSI_WINDOW_PACKETS;
    if (w->count < CSI_WINDOW_PACKETS) {
        w->count++;
    }
    w->subcarriers = CSI_MODEL_SUBCARRIERS;
    return true;
}

bool csi_window_ready(const csi_window_t *w)
{
    return w && w->count >= CSI_WINDOW_PACKETS;
}

void csi_window_copy(const csi_window_t *w, uint8_t *out)
{
    static const uint8_t zero[CSI_MODEL_SUBCARRIERS];

    if (!w || !out) {
        return;
    }

    const uint16_t start = (w->head + CSI_WINDOW_PACKETS - w->count) % CSI_WINDOW_PACKETS;
    for (uint16_t i = 0; i < CSI_WINDOW_PACKETS; i++) {
        const uint8_t *src = (i < w->count) ? w->amp[(start + i) % CSI_WINDOW_PACKETS] : zero;
        memcpy(out + i * CSI_MODEL_SUBCARRIERS, src, CSI_MODEL_SUBCARRIERS);
    }
}

float csi_window_motion(const csi_window_t *w)
{
    if (!w || w->count < 2) {
        return 0.0f;
    }

    const uint16_t start = (w->head + CSI_WINDOW_PACKETS - w->count) % CSI_WINDOW_PACKETS;
    float sum = 0.0f;
    uint32_t count = 0;

    for (uint16_t i = 1; i < w->count; i++) {
        const uint8_t *prev = w->raw[(start + i - 1) % CSI_WINDOW_PACKETS];
        const uint8_t *cur = w->raw[(start + i) % CSI_WINDOW_PACKETS];
        for (uint16_t k = 0; k < CSI_MODEL_SUBCARRIERS; k++) {
            sum += fabsf((float)cur[k] - (float)prev[k]);
            count++;
        }
    }

    return count ? (sum / (float)count) / 255.0f : 0.0f;
}
