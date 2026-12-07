#pragma once
#include "core/data_struct.h"
#include "core/config.h"

class FSRSensor {
public:
    void     begin();
    void     calibrate(uint32_t durationMs = 3000);         // 1단계: 발 들기 (전기 오프셋)
    void     calibrateStanding(uint32_t durationMs = 3000); // 2단계: 서기 (체중/신발 적응)
    void     read(FSRReading& out);
    uint16_t getBaseline(uint8_t idx) const  { return _baseline[idx]; }
    uint32_t getZoneThresh(uint8_t zone) const { return _zoneThresh[zone]; } // 0=toe 1=mid 2=heel

    // NVS(영구 저장)에 캘리브레이션 결과 저장/로드 — 최초 1회만 캘리브레이션하면 되도록
    bool loadCalibration();   // 저장된 값이 있으면 true
    void saveCalibration();

private:
    uint16_t readPin(uint8_t idx);
    uint16_t _baseline[6]   = {};
    uint32_t _zoneThresh[3] = {FSR_GND_THRESH, FSR_GND_THRESH, FSR_GND_THRESH};
    float    _ema[6]        = {};  // 지수이동평균 필터 상태
};
