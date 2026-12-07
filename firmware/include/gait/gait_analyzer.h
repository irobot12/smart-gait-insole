#pragma once
#include "core/data_struct.h"
#include "core/config.h"

class GaitAnalyzer {
public:
    void update(const FSRReading& fsr, const IMUReading& imu, FootState& out);
    void reset();
    void setZoneThresholds(uint32_t toe, uint32_t mid, uint32_t heel);

private:
    GaitPhase _phase      = GaitPhase::SWING;
    uint32_t  _toeThresh  = FSR_GND_THRESH;
    uint32_t  _midThresh  = FSR_GND_THRESH;
    uint32_t  _heelThresh = FSR_GND_THRESH;

    // 착지 판정용 — 구역별 최초 접촉 시각 (디바운싱 + 타이밍 비교)
    uint32_t _toeOnsetMs  = 0;
    uint32_t _midOnsetMs  = 0;
    uint32_t _heelOnsetMs = 0;
    bool     _landingPending = false;  // toe/mid 타이밍이 비슷해 FOOT_FLAT까지 판정 보류 중

    // 유령 접촉 필터 — 발이 떠 있는데도 한두 프레임만 잠깐 임계값을 넘는
    // 센서가 있어 (재료/접촉저항 잔류 특성) 위상 판정을 망치므로,
    // 연속 프레임 동안 유지된 접촉만 "진짜 접촉"으로 인정
    static constexpr uint8_t CONFIRM_FRAMES = 2;
    uint8_t _toeStreak  = 0;
    uint8_t _midStreak  = 0;
    uint8_t _heelStreak = 0;

    // IMU 기반 공중(스윙) 판정 — 각속도가 크면 그 시점부터 일정 시간 동안
    // FSR 접촉을 강제로 무시 (잔류 접촉저항으로 인한 유령 접촉 차단)
    uint32_t _airborneUntilMs = 0;

    // IMU 지표 — 축 방향 무관한 크기/변동폭 기반 (장착 오차에 강건)
    static constexpr int WOBBLE_WINDOW = 10;
    float    _impactG = 0.0f;
    float    _gyBuf[WOBBLE_WINDOW] = {};
    uint8_t  _gyIdx = 0;
    uint8_t  _gyCount = 0;
};
