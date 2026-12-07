#pragma once
#include <stdint.h>

// 보행 위상: 공중 → 뒷꿈치 착지 → 발 전체 → 앞꿈치 이지
enum class GaitPhase : uint8_t {
    SWING            = 0,
    HEEL_STRIKE      = 1,  // 뒷꿈치 먼저 착지 (러닝에서 부상 위험)
    MID_STRIKE       = 2,  // 중간발 먼저 착지 (러닝 권장)
    FOREFOOT_STRIKE  = 3,  // 앞꿈치 먼저 착지 (스프린트)
    FOOT_FLAT        = 4,  // 발 전체 접지
    TOE_OFF          = 5,  // 앞꿈치 이지
};

// FSR 6채널 원시 데이터
struct FSRReading {
    uint16_t raw[6];      // ADC 값 0~4095
    float    voltage[6];  // 실제 전압 (V)
    uint32_t timestamp;   // millis()
};

// MPU6050 원시 데이터
struct IMUReading {
    float    ay, az;      // 가속도 (g) — ax 제외
    float    gx, gy;      // 각속도 (deg/s) — gz 제외
    uint32_t timestamp;
};

// GaitAnalyzer가 계산한 발 상태
struct FootState {
    uint16_t  toePressure;   // 앞꿈치 구역 합계
    uint16_t  midPressure;   // 중간 구역 합계
    uint16_t  heelPressure;  // 뒷꿈치 구역 합계
    float     toeRatio;      // 전체 대비 비율 0.0~1.0
    float     midRatio;
    float     heelRatio;
    bool      toeContact;    // 접지 여부
    bool      midContact;
    bool      heelContact;
    GaitPhase phase;

    // IMU 기반 지표 — 축 방향에 무관하게 계산 (장착 방향 오차에 강건)
    float     impactG;   // 착지 순간 가속도 크기 √(ay²+az²) [g] — 충격 강도
    float     wobble;    // 최근 각속도 변동폭(표준편차) [dps] — 발목 흔들림/불안정성
};

// FreeRTOS 큐를 통해 SensorTask → BleTask로 전달되는 단위
struct SensorFrame {
    char       foot;   // 'L' or 'R'
    uint8_t    seq;    // 0~255 순환 시퀀스
    FSRReading fsr;
    IMUReading imu;
    FootState  state;
};

// BLE NOTIFY로 전송하는 압축 패킷 (32 bytes)
//  float 대신 정수로 압축: accel×1000, gyro×10
struct __attribute__((packed)) BlePacket {
    uint8_t  foot;      // 0=왼발, 1=오른발
    uint8_t  seq;
    uint32_t t;         // millis()
    uint16_t fsr[6];    // raw ADC 0~4095
    int16_t  ay, az;       // accel × 1000  (단위: mg) — ax 제외
    int16_t  gx, gy;       // gyro  × 10   (단위: 0.1 dps) — gz 제외
    uint8_t  phase;
    uint8_t  flags;     // bit0=앞꿈치, bit1=중간, bit2=뒷꿈치 접지
    uint16_t impact;    // 착지 충격 크기 × 100  (g 단위, 0~약 300)
    uint16_t wobble;    // 흔들림(각속도 표준편차) × 10  (dps 단위)
};
// 크기 확인: 1+1+4+12+8+1+1+2+2 = 32 bytes
