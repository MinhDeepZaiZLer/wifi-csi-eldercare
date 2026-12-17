#include "infer.h"

#include <cmath>
#include <cstring>

#include "esp_heap_caps.h"
#include "esp_log.h"
#include "model_wifall_config.h"
#include "sdkconfig.h"
#include "tensorflow/lite/micro/micro_interpreter.h"
#include "tensorflow/lite/micro/micro_mutable_op_resolver.h"
#include "tensorflow/lite/micro/schema/schema_generated.h"

extern const uint8_t model_wifall_tflite_start[] asm("_binary_model_wifall_tflite_start");
extern const uint8_t model_wifall_tflite_end[] asm("_binary_model_wifall_tflite_end");

static const char *TAG = "infer";
static constexpr float kMotionThreshold =
    (float)CONFIG_WIFALL_MOTION_THRESHOLD_X10000 / 10000.0f;
static constexpr float kFallScoreThreshold =
    (float)CONFIG_WIFALL_FALL_SCORE_THRESHOLD_X100 / 100.0f;

static tflite::MicroInterpreter *g_interpreter = nullptr;
static TfLiteTensor *g_input = nullptr;
static TfLiteTensor *g_output = nullptr;
static uint8_t *g_arena = nullptr;
static float g_scores[WIFALL_NUM_CLASSES];
static bool g_model_ready = false;
static int g_fall_class = -1;

static void release_model(void)
{
    delete g_interpreter;
    g_interpreter = nullptr;
    g_input = nullptr;
    g_output = nullptr;
    if (g_arena) {
        heap_caps_free(g_arena);
        g_arena = nullptr;
    }
    g_model_ready = false;
}

static void set_fallback_result(float motion, infer_result_t *out)
{
    out->motion = motion;
    out->presence = motion > kMotionThreshold;
    out->state = out->presence ? "motion" : "empty";
    out->fall = false;
    out->fall_score = 0.0f;
    out->model_ok = false;
    for (int i = 0; i < WIFALL_NUM_CLASSES; i++) {
        out->scores[i] = 0.0f;
    }
}

static void register_ops(tflite::MicroMutableOpResolver<24> &resolver)
{
    resolver.AddConv2D();
    resolver.AddDepthwiseConv2D();
    resolver.AddFullyConnected();
    resolver.AddSoftmax();
    resolver.AddReshape();
    resolver.AddRelu();
    resolver.AddRelu6();
    resolver.AddAdd();
    resolver.AddMul();
    resolver.AddSub();
    resolver.AddMean();
    resolver.AddMaxPool2D();
    resolver.AddPad();
    resolver.AddPadV2();
    resolver.AddQuantize();
    resolver.AddDequantize();
    resolver.AddRsqrt();
}

static int find_fall_class(void)
{
    for (int i = 0; i < WIFALL_NUM_CLASSES; i++) {
        if (std::strcmp(WIFALL_CLASS_NAMES[i], "fall") == 0) {
            return i;
        }
    }
    return -1;
}

bool infer_init(void)
{
    const size_t model_size = (size_t)(model_wifall_tflite_end - model_wifall_tflite_start);
    if (model_size < 2048) {
        ESP_LOGW(TAG, "model_wifall.tflite là placeholder (%u B); dùng fallback rule-based",
                 (unsigned)model_size);
        return false;
    }

    const tflite::Model *model = tflite::GetModel(model_wifall_tflite_start);
    if (model->version() != TFLITE_SCHEMA_VERSION) {
        ESP_LOGE(TAG, "schema %d != %d", (int)model->version(), TFLITE_SCHEMA_VERSION);
        return false;
    }

    const size_t arena_size = (size_t)CONFIG_WIFALL_TFLM_ARENA_KB * 1024U;
    g_arena = (uint8_t *)heap_caps_malloc(arena_size, MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT);
    if (!g_arena) {
        ESP_LOGW(TAG, "không đủ PSRAM cho arena %u KB", (unsigned)CONFIG_WIFALL_TFLM_ARENA_KB);
        return false;
    }

    static tflite::MicroMutableOpResolver<24> resolver;
    register_ops(resolver);

    g_interpreter = new tflite::MicroInterpreter(model, resolver, g_arena, arena_size);
    if (g_interpreter->AllocateTensors() != kTfLiteOk) {
        ESP_LOGE(TAG, "AllocateTensors thất bại (arena %u KB)", (unsigned)CONFIG_WIFALL_TFLM_ARENA_KB);
        delete g_interpreter;
        g_interpreter = nullptr;
        heap_caps_free(g_arena);
        g_arena = nullptr;
        return false;
    }

    g_input = g_interpreter->input(0);
    g_output = g_interpreter->output(0);
    if (!g_input || !g_output || !g_input->dims || !g_output->dims ||
        g_input->dims->size != 4 ||
        g_input->dims->data[0] != 1 ||
        g_input->dims->data[1] != WIFALL_INPUT_WINDOW ||
        g_input->dims->data[2] != WIFALL_INPUT_SUBCARRIERS ||
        g_input->dims->data[3] != 1 ||
        g_output->dims->size != 2 || g_output->dims->data[0] != 1 ||
        g_output->dims->data[1] != WIFALL_NUM_CLASSES ||
        (g_input->type != kTfLiteInt8 && g_input->type != kTfLiteFloat32) ||
        (g_output->type != kTfLiteInt8 && g_output->type != kTfLiteFloat32)) {
        ESP_LOGE(TAG, "Model tensor contract không khớp input [1,%d,%d,1], output [1,%d]",
                 WIFALL_INPUT_WINDOW, WIFALL_INPUT_SUBCARRIERS, WIFALL_NUM_CLASSES);
        release_model();
        return false;
    }

    g_fall_class = find_fall_class();
    if (g_fall_class < 0) {
        ESP_LOGE(TAG, "Model không có class 'fall'");
        release_model();
        return false;
    }

    g_model_ready = true;
    ESP_LOGI(TAG, "TFLM sẵn sàng: model=%u B arena=%u KB in=%s out=%s",
             (unsigned)model_size, (unsigned)CONFIG_WIFALL_TFLM_ARENA_KB,
             g_input->type == kTfLiteInt8 ? "int8" : "float",
             g_output->type == kTfLiteInt8 ? "int8" : "float");
    return true;
}

void infer_run(const csi_window_t *w, float motion, infer_result_t *out)
{
    if (!out) {
        return;
    }

    if (!g_model_ready || !w || !g_input || !g_output) {
        set_fallback_result(motion, out);
        return;
    }

    static uint8_t raw[WIFALL_INPUT_WINDOW * WIFALL_INPUT_SUBCARRIERS];
    csi_window_copy(w, raw);

    const int n = WIFALL_INPUT_WINDOW * WIFALL_INPUT_SUBCARRIERS;
    if (g_input->type == kTfLiteInt8) {
        for (int i = 0; i < n; i++) {
            float q = (float)raw[i] / WIFALL_INPUT_SCALE + WIFALL_INPUT_ZERO_POINT;
            g_input->data.int8[i] = (int8_t)std::max(-128, std::min(127, (int)std::lround(q)));
        }
    } else {
        for (int i = 0; i < n; i++) {
            g_input->data.f[i] = (float)raw[i];
        }
    }

    if (g_interpreter->Invoke() != kTfLiteOk) {
        ESP_LOGE(TAG, "TFLM Invoke thất bại");
        set_fallback_result(motion, out);
        return;
    }

    for (int i = 0; i < WIFALL_NUM_CLASSES; i++) {
        if (g_output->type == kTfLiteInt8) {
            g_scores[i] = ((int)g_output->data.int8[i] - WIFALL_OUTPUT_ZERO_POINT) * WIFALL_OUTPUT_SCALE;
        } else {
            g_scores[i] = g_output->data.f[i];
        }
    }

    int best = 0;
    for (int i = 1; i < WIFALL_NUM_CLASSES; i++) {
        if (g_scores[i] > g_scores[best]) {
            best = i;
        }
    }

    out->fall_score = (g_fall_class >= 0) ? g_scores[g_fall_class] : 0.0f;
    if (motion <= kMotionThreshold) {
        out->state = "empty";
        out->presence = false;
        out->fall = false;
    } else {
        const bool confident_fall =
            best == g_fall_class && out->fall_score >= kFallScoreThreshold;
        out->state = (best == g_fall_class && !confident_fall)
                         ? "motion"
                         : WIFALL_CLASS_NAMES[best];
        out->presence = true;
        out->fall = confident_fall;
    }
    out->motion = motion;
    out->model_ok = true;
    for (int i = 0; i < WIFALL_NUM_CLASSES; i++) {
        out->scores[i] = g_scores[i];
    }
}
