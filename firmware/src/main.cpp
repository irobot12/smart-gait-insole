#include <Arduino.h>
#include "soc/soc.h"
#include "soc/rtc_cntl_reg.h"
#include "core/config.h"
#include "core/data_struct.h"
#include "sensors/fsr.h"
#include "sensors/imu.h"
#include "gait/gait_analyzer.h"
#include "ble/ble_server.h"

static FSRSensor    fsr;
static IMUSensor    imu;
static GaitAnalyzer gait;
static BleServer    ble;

static const char* phaseNames[] = {
    "SWING", "HEEL_STRIKE", "MID_STRIKE", "FOREFOOT_STRIKE", "FOOT_FLAT", "TOE_OFF"
};

static void runCalibration() {
    Serial.println("[1] 캘리브레이션 1/2 — 발을 들어올리세요 (5초)");
    fsr.calibrate();
    Serial.printf("    baseline: [0]%4d [1]%4d [2]%4d [3]%4d [4]%4d [5]%4d\n",
        fsr.getBaseline(0), fsr.getBaseline(1), fsr.getBaseline(2),
        fsr.getBaseline(3), fsr.getBaseline(4), fsr.getBaseline(5));

    Serial.println("[1] 캘리브레이션 2/2 — 편히 서주세요 (5초)");
    fsr.calibrateStanding();
    Serial.printf("    zone thresh: toe:%4d  mid:%4d  heel:%4d\n",
        fsr.getZoneThresh(0), fsr.getZoneThresh(1), fsr.getZoneThresh(2));

    fsr.saveCalibration();
    gait.setZoneThresholds(fsr.getZoneThresh(0), fsr.getZoneThresh(1), fsr.getZoneThresh(2));
    gait.reset();
}

// 깊이 1: xQueueOverwrite 요구사항 + 항상 최신 프레임 유지
static QueueHandle_t sensorQueue;

// ── SensorTask: Core 1, 50Hz ──────────────────────────
static void sensorTask(void*) {
    Serial.println("[4] SensorTask 시작");

    TickType_t lastWake = xTaskGetTickCount();
    uint8_t    seq      = 0;

    for (;;) {
        if (ble.consumeRecalRequest()) {
            Serial.println("[1] 앱 요청으로 재캘리브레이션 시작");
            runCalibration();
        }

        SensorFrame frame;
        frame.foot = FOOT_SIDE;
        frame.seq  = seq++;

        fsr.read(frame.fsr);
        imu.read(frame.imu);
        gait.update(frame.fsr, frame.imu, frame.state);

        if (seq % 25 == 0) {
            const auto& f = frame.fsr;
            const auto& m = frame.imu;
            const auto& s = frame.state;
            Serial.println("----");
            Serial.printf("FSR [0]%4d [1]%4d [2]%4d [3]%4d [4]%4d [5]%4d\n",
                f.raw[0], f.raw[1], f.raw[2], f.raw[3], f.raw[4], f.raw[5]);
            Serial.printf("zone toe:%5d%s mid:%5d%s heel:%5d%s  phase:%s\n",
                s.toePressure,  s.toeContact  ? "*" : " ",
                s.midPressure,  s.midContact  ? "*" : " ",
                s.heelPressure, s.heelContact ? "*" : " ",
                phaseNames[uint8_t(s.phase)]);
            Serial.printf("IMU  ay:%5.2f az:%5.2f  gx:%6.1f gy:%6.1f\n",
                m.ay, m.az, m.gx, m.gy);
        }

        // BleTask가 처리 중이면 이전 프레임을 덮어씀 (항상 최신 유지)
        xQueueOverwrite(sensorQueue, &frame);

        vTaskDelayUntil(&lastWake, pdMS_TO_TICKS(SENSOR_PERIOD_MS));
    }
}

// ── BleTask: Core 0 (BLE 스택과 같은 코어) ────────────
static void bleTask(void*) {
    SensorFrame frame;

    for (;;) {
        // 최대 100ms 대기 후 타임아웃이면 다시 대기
        if (xQueueReceive(sensorQueue, &frame, pdMS_TO_TICKS(100))) {
            ble.sendFrame(frame);
        }
    }
}

// ─────────────────────────────────────────────────────

void setup() {
    WRITE_PERI_REG(RTC_CNTL_BROWN_OUT_REG, 0);  // brownout 감지 비활성화 (테스트용)
    Serial.begin(115200);
    delay(500);  // 시리얼 안정화 대기
    Serial.println("=== BOOT ===");

    Serial.println("[1] FSR init...");
    fsr.begin();

    if (fsr.loadCalibration()) {
        Serial.println("[1] 저장된 캘리브레이션 로드됨 (최초 1회 이후 생략)");
        Serial.printf("    baseline: [0]%4d [1]%4d [2]%4d [3]%4d [4]%4d [5]%4d\n",
            fsr.getBaseline(0), fsr.getBaseline(1), fsr.getBaseline(2),
            fsr.getBaseline(3), fsr.getBaseline(4), fsr.getBaseline(5));
        Serial.printf("    zone thresh: toe:%4d  mid:%4d  heel:%4d\n",
            fsr.getZoneThresh(0), fsr.getZoneThresh(1), fsr.getZoneThresh(2));
        gait.setZoneThresholds(fsr.getZoneThresh(0), fsr.getZoneThresh(1), fsr.getZoneThresh(2));
    } else {
        Serial.println("[1] 저장된 캘리브레이션 없음 — 최초 캘리브레이션 진행");
        runCalibration();
    }

    Serial.println("[1] FSR OK");

    Serial.println("[2] IMU init...");
    if (!imu.begin()) {
        Serial.println("[WARN] IMU 응답 없음 — 배선 확인 (SDA=21, SCL=22)");
    } else {
        Serial.println("[2] IMU OK");
    }

    Serial.println("[3] BLE init...");
    ble.begin(BLE_DEVICE_NAME);
    Serial.println("[3] BLE OK");

    sensorQueue = xQueueCreate(1, sizeof(SensorFrame));

    xTaskCreatePinnedToCore(
        sensorTask, "SensorTask",
        SENSOR_TASK_STACK, nullptr,
        SENSOR_TASK_PRIO,  nullptr, SENSOR_TASK_CORE
    );

    xTaskCreatePinnedToCore(
        bleTask, "BleTask",
        BLE_TASK_STACK, nullptr,
        BLE_TASK_PRIO,  nullptr, BLE_TASK_CORE
    );
}

void loop() {
    // 모든 작업은 FreeRTOS 태스크에서 처리
    vTaskDelay(portMAX_DELAY);
}
