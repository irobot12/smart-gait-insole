#include "gait/gait_analyzer.h"
#include "core/config.h"
#include <Arduino.h>
#include <cmath>

void GaitAnalyzer::reset() {
    _phase = GaitPhase::SWING;
    _toeOnsetMs = _midOnsetMs = _heelOnsetMs = 0;
    _landingPending = false;
    _toeStreak = _midStreak = _heelStreak = 0;
    _airborneUntilMs = 0;
    _impactG = 0.0f;
    _gyIdx = _gyCount = 0;
    for (auto& v : _gyBuf) v = 0.0f;
}

void GaitAnalyzer::setZoneThresholds(uint32_t toe, uint32_t mid, uint32_t heel) {
    _toeThresh  = toe;
    _midThresh  = mid;
    _heelThresh = heel;
}

void GaitAnalyzer::update(const FSRReading& fsr, const IMUReading& imu, FootState& out) {

    // ── 0. IMU 지표 (축 방향과 무관 — 장착 오차에 강건) ──
    // 가속도 크기: 착지 순간의 충격 강도 (어느 축이 메인이든 magnitude는 동일)
    const float accelMag = sqrtf(imu.ay * imu.ay + imu.az * imu.az);

    // 각속도 변동폭: 최근 N프레임 gy의 표준편차 → 흔들림/불안정성
    _gyBuf[_gyIdx] = imu.gy;
    _gyIdx = uint8_t((_gyIdx + 1) % WOBBLE_WINDOW);
    if (_gyCount < WOBBLE_WINDOW) _gyCount++;
    float gyMean = 0.0f;
    for (int i = 0; i < _gyCount; i++) gyMean += _gyBuf[i];
    gyMean /= _gyCount;
    float gyVar = 0.0f;
    for (int i = 0; i < _gyCount; i++) { float d = _gyBuf[i] - gyMean; gyVar += d * d; }
    gyVar /= _gyCount;
    out.wobble = sqrtf(gyVar);

    // ── 1. 구역별 압력 합계 ───────────────────────────
    out.toePressure  = fsr.raw[0] + fsr.raw[1];
    out.midPressure  = fsr.raw[2] + fsr.raw[3];
    out.heelPressure = fsr.raw[4] + fsr.raw[5];

    uint32_t total = out.toePressure + out.midPressure + out.heelPressure;
    if (total > 0) {
        out.toeRatio  = float(out.toePressure)  / total;
        out.midRatio  = float(out.midPressure)  / total;
        out.heelRatio = float(out.heelPressure) / total;
    } else {
        out.toeRatio = out.midRatio = out.heelRatio = 0.0f;
    }

    // ── 2. 접지 판정 ──────────────────────────────────
    out.toeContact  = out.toePressure  >= _toeThresh;
    out.midContact  = out.midPressure  >= _midThresh;
    out.heelContact = out.heelPressure >= _heelThresh;

    // IMU 기반 "공중" 판정 — 발이 빠르게 회전(스윙) 중이면 FSR이 잔류 접촉저항으로
    // 잠깐 임계값을 넘어도 실제로는 공중이므로 그 값을 통째로 무시한다.
    // 각속도가 큰 동안 + 착지 직후 잠깐의 잔향까지 AIRBORNE_HOLD_MS 동안 유지
    constexpr uint32_t AIRBORNE_HOLD_MS = 60;
    const uint32_t nowMs = millis();
    bool spinningFast = fabsf(imu.gy) > IMU_LIFTOFF_DPS || fabsf(imu.gx) > IMU_LIFTOFF_DPS;
    if (spinningFast) _airborneUntilMs = nowMs + AIRBORNE_HOLD_MS;
    bool airborne = (_airborneUntilMs != 0) && (nowMs < _airborneUntilMs);
    if (airborne) {
        out.toeContact = out.midContact = out.heelContact = false;
    }

    // 유령 접촉 필터 — 발이 떠 있어도 한두 프레임만 잠깐 임계값을 넘는 센서가
    // 있어 (재료 잔류 접촉저항) 위상 판정을 망치므로, CONFIRM_FRAMES 연속으로
    // 유지된 접촉만 위상 판정에서 "진짜 접촉"으로 인정한다
    _toeStreak  = out.toeContact  ? min<uint8_t>(_toeStreak  + 1, CONFIRM_FRAMES) : 0;
    _midStreak  = out.midContact  ? min<uint8_t>(_midStreak  + 1, CONFIRM_FRAMES) : 0;
    _heelStreak = out.heelContact ? min<uint8_t>(_heelStreak + 1, CONFIRM_FRAMES) : 0;
    bool cToe  = _toeStreak  >= CONFIRM_FRAMES;
    bool cMid  = _midStreak  >= CONFIRM_FRAMES;
    bool cHeel = _heelStreak >= CONFIRM_FRAMES;
    bool anyContact = cToe || cMid || cHeel;

    // ── 3. 보행 위상 상태 머신 ────────────────────────
    switch (_phase) {

        case GaitPhase::SWING: {
            const uint32_t now = millis();
            constexpr uint32_t DEBOUNCE_MS    = 5;   // 노이즈성 순간 접촉 무시
            constexpr uint32_t TIMING_GAP_MS  = 30;  // 이 이상 차이나면 "먼저 닿은" 구역으로 확정
            constexpr uint32_t HEEL_GRACE_MS  = 40;  // 뒤꿈치 감지가 살짝 늦을 수 있으므로,
                                                      // 최초 접촉 후 이 시간 동안은 토/미드 확정을 보류해 뒤꿈치에 우선권을 줌

            if (!anyContact) {
                // 아직 공중 — 다음 착지 판정을 위해 초기화
                _toeOnsetMs = _midOnsetMs = _heelOnsetMs = 0;
                _landingPending = false;
                break;
            }

            // 구역별 최초 접촉 시각 기록 (한 번만, 확정된 접촉 기준)
            if (cHeel && _heelOnsetMs == 0) _heelOnsetMs = now;
            if (cToe  && _toeOnsetMs  == 0) _toeOnsetMs  = now;
            if (cMid  && _midOnsetMs  == 0) _midOnsetMs  = now;

            auto finish = [&](GaitPhase p) {
                _phase = p;
                _impactG = accelMag;  // 착지 확정 순간의 가속도 크기를 충격 강도로 기록
                _toeOnsetMs = _midOnsetMs = _heelOnsetMs = 0;
                _landingPending = false;
            };

            // 1) 뒤꿈치는 타이밍으로 확정 — 디바운싱 후 재판단 없이 바로 HEEL_STRIKE
            if (_heelOnsetMs != 0 && now - _heelOnsetMs >= DEBOUNCE_MS) {
                finish(GaitPhase::HEEL_STRIKE);
                break;
            }

            // 뒤꿈치가 아직 미확정인 상태에서, 최초 접촉으로부터 HEEL_GRACE_MS 안이라면
            // 뒤꿈치가 살짝 늦게 감지될 가능성이 있으므로 토/미드 확정을 보류 (뒤꿈치 우선권)
            uint32_t earliestOnset = _toeOnsetMs;
            if (_midOnsetMs != 0 && (earliestOnset == 0 || _midOnsetMs < earliestOnset)) earliestOnset = _midOnsetMs;
            bool inHeelGrace = (earliestOnset != 0) && (now - earliestOnset < HEEL_GRACE_MS);

            // 2) 뒤꿈치가 아니라면 앞꿈치 vs 미드풋 — 먼저 "타이밍 차이"로 판단 시도
            if (!inHeelGrace && !_landingPending && _toeOnsetMs != 0 && _midOnsetMs != 0) {
                long diff = (long)_toeOnsetMs - (long)_midOnsetMs;
                if (labs(diff) > (long)TIMING_GAP_MS) {
                    finish(diff < 0 ? GaitPhase::FOREFOOT_STRIKE : GaitPhase::MID_STRIKE);
                } else {
                    // 타이밍 차이가 작아 애매함 → FOOT_FLAT 수준 접지까지 비율로 보류 판단
                    _landingPending = true;
                }
            }

            // 3) 보류 상태: 거의 발 전체가 닿은 시점에 압력 비율로 최종 확정 (뒤꿈치 유예 종료 후)
            if (!inHeelGrace && _landingPending && cToe && cMid) {
                finish(out.toeRatio > 0.45f ? GaitPhase::FOREFOOT_STRIKE : GaitPhase::MID_STRIKE);
            }
            break;
        }

        case GaitPhase::HEEL_STRIKE:
            if      (cMid || cToe)    _phase = GaitPhase::FOOT_FLAT;
            else if (!anyContact)     _phase = GaitPhase::SWING;
            break;

        case GaitPhase::MID_STRIKE:
            if      (cToe || cHeel)   _phase = GaitPhase::FOOT_FLAT;
            else if (!anyContact)     _phase = GaitPhase::SWING;
            break;

        case GaitPhase::FOREFOOT_STRIKE: {
            bool toeOnly = cToe && !cMid && !cHeel;
            if      (cMid || cHeel)   _phase = GaitPhase::FOOT_FLAT;
            else if (toeOnly)         _phase = GaitPhase::TOE_OFF;
            else if (!anyContact)     _phase = GaitPhase::SWING;
            break;
        }

        case GaitPhase::FOOT_FLAT: {
            bool toeOnly = cToe && !cMid && !cHeel;
            if      (toeOnly)         _phase = GaitPhase::TOE_OFF;
            else if (!anyContact)     _phase = GaitPhase::SWING;
            break;
        }

        case GaitPhase::TOE_OFF:
            if      (!anyContact)     _phase = GaitPhase::SWING;
            else if (cHeel)           _phase = GaitPhase::HEEL_STRIKE;
            break;
    }

    out.phase   = _phase;
    out.impactG = _impactG;
}
