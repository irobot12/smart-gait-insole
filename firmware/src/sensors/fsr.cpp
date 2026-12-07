#include "sensors/fsr.h"
#include "core/config.h"
#include <Arduino.h>
#include <Preferences.h>
#include <cmath>

static const char* NVS_NS = "fsr_cal";

bool FSRSensor::loadCalibration() {
    Preferences prefs;
    if (!prefs.begin(NVS_NS, true)) return false;  // 읽기 전용 — 네임스페이스 없으면 false
    bool ok = prefs.isKey("done") && prefs.getBool("done", false);
    if (ok) {
        prefs.getBytes("baseline", _baseline,   sizeof(_baseline));
        prefs.getBytes("thresh",   _zoneThresh, sizeof(_zoneThresh));
    }
    prefs.end();
    return ok;
}

void FSRSensor::saveCalibration() {
    Preferences prefs;
    if (!prefs.begin(NVS_NS, false)) return;
    prefs.putBytes("baseline", _baseline,   sizeof(_baseline));
    prefs.putBytes("thresh",   _zoneThresh, sizeof(_zoneThresh));
    prefs.putBool("done", true);
    prefs.end();
}

void FSRSensor::begin() {
    // 12비트 ADC: 0~4095 (기본 10비트는 0~1023)
    analogSetWidth(12);

    for (int i = 0; i < NUM_FSR; i++) {
        pinMode(FSR_PINS[i], INPUT);
        // ADC_11db: 측정 범위 0~3.3V (기본 ADC_0db는 0~1.1V)
        analogSetPinAttenuation(FSR_PINS[i], ADC_11db);
    }
}

uint16_t FSRSensor::readPin(uint8_t idx) {
    analogRead(FSR_PINS[idx]);  // MUX 채널 전환 후 ADC 안정화 (첫 샘플 버림)

    // FSR 소재 특성상 순간적으로 값이 크게 튀는 샘플이 섞임 (접촉 저항 불안정).
    // 단순 평균은 이런 튐에 그대로 끌려가므로, 정렬 후 중앙값 기준으로
    // 크게 벗어난 샘플(이상치)은 버리고 나머지만 평균 — 스파이크에 강건해짐
    uint16_t samples[FSR_SAMPLES];
    for (int i = 0; i < FSR_SAMPLES; i++) samples[i] = analogRead(FSR_PINS[idx]);

    // 삽입 정렬 (FSR_SAMPLES가 작으므로 충분히 빠름)
    for (int i = 1; i < FSR_SAMPLES; i++) {
        uint16_t key = samples[i];
        int j = i - 1;
        while (j >= 0 && samples[j] > key) { samples[j + 1] = samples[j]; j--; }
        samples[j + 1] = key;
    }
    uint16_t median = samples[FSR_SAMPLES / 2];

    constexpr uint16_t OUTLIER_GATE = 300;  // 중앙값에서 이만큼 벗어나면 이상치로 간주
    uint32_t sum = 0;
    uint32_t cnt = 0;
    for (int i = 0; i < FSR_SAMPLES; i++) {
        uint16_t v = samples[i];
        uint16_t dev = (v > median) ? (v - median) : (median - v);
        if (dev <= OUTLIER_GATE) { sum += v; cnt++; }
    }
    return cnt ? uint16_t(sum / cnt) : median;
}

void FSRSensor::calibrate(uint32_t durationMs) {
    // 1단계: 발 든 상태에서 전기 오프셋 측정
    uint32_t sums[NUM_FSR] = {};
    uint32_t count = 0;
    uint32_t end = millis() + durationMs;

    while (millis() < end) {
        for (int i = 0; i < NUM_FSR; i++) sums[i] += readPin(i);
        count++;
        delay(20);
    }

    for (int i = 0; i < NUM_FSR; i++) {
        _baseline[i] = count ? uint16_t(sums[i] / count) : 0;
    }
}

void FSRSensor::calibrateStanding(uint32_t durationMs) {
    // 2단계: 편히 선 상태에서 구역별 정적 하중 측정 → 동적 threshold 계산
    uint32_t sums[NUM_FSR] = {};
    uint32_t count = 0;
    uint32_t end = millis() + durationMs;

    while (millis() < end) {
        for (int i = 0; i < NUM_FSR; i++) {
            uint16_t raw = readPin(i);
            sums[i] += (raw > _baseline[i]) ? (raw - _baseline[i]) : 0;
        }
        count++;
        delay(20);
    }

    if (count == 0) return;

    // 구역 합계 (쌍으로 묶음)
    uint32_t zoneStand[3] = {
        (sums[0] + sums[1]) / count,  // toe
        (sums[2] + sums[3]) / count,  // mid
        (sums[4] + sums[5]) / count,  // heel
    };

    // threshold = 서있는 압력의 35% — 보행 중 순간 접지(특히 heel strike)는
    // 양발 정적 체중 분산보다 압력이 낮으므로 너무 높게 잡으면 접지 판정 자체가 안 됨
    const uint32_t minThresh = FSR_GND_THRESH / 4;
    for (int z = 0; z < 3; z++) {
        _zoneThresh[z] = max(uint32_t(zoneStand[z] * 0.35f), minThresh);
    }
}

void FSRSensor::read(FSRReading& out) {
    out.timestamp = millis();
    for (int i = 0; i < NUM_FSR; i++) {
        uint16_t raw  = readPin(i);
        uint16_t val  = (raw > _baseline[i]) ? (raw - _baseline[i]) : 0;

        // 프레임 간 점프 제한 — 한 번의 읽기 구간(10샘플) 내내 접촉저항이
        // 불안정해서 readPin의 중앙값 필터로도 못 거른 "통째로 튄" 프레임을
        // 직전 EMA 대비 변화폭으로 한 번 더 검증. 정상 보행에서 한 프레임(20ms)
        // 사이의 압력 변화는 JUMP_LIMIT을 넘기 어려우므로, 넘으면 절반만 반영
        constexpr float JUMP_LIMIT = 400.0f;
        float diff = val - _ema[i];
        if (fabsf(diff) > JUMP_LIMIT) {
            val = uint16_t(_ema[i] + diff * 0.5f);
        }

        // EMA 필터: alpha=0.3 (낮을수록 더 smooth, 0.1~0.4 범위 권장)
        constexpr float alpha = 0.3f;
        _ema[i] = alpha * val + (1.0f - alpha) * _ema[i];

        // 노이즈 게이트: 50 이하 잡음 제거
        out.raw[i]     = (_ema[i] > 50) ? uint16_t(_ema[i]) : 0;
        out.voltage[i] = out.raw[i] * (FSR_VREF / FSR_ADC_MAX);
    }
}
