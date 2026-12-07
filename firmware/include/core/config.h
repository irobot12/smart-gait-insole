#pragma once //중복처리 방지

// ── 발 구분: 오른발='R', 왼발='L' ─────────────────────
#define FOOT_SIDE       'L' //왼발은 L
#define BLE_DEVICE_NAME "SmartInsole-L" //왼발은 L

// ── FSR 핀 (ADC1 전용 — BLE 켜도 사용 가능) ───────────
//  인덱스 규칙: [짝수]=안쪽(medial/엄지방향)  [홀수]=바깥쪽(lateral)
//  순서:  [0][1]=앞꿈치  [2][3]=중간  [4][5]=뒷꿈치
//         medlat         medlat        medlat
//
//  왼발은 거울상이므로 쌍 내 핀 순서를 뒤집어 의미를 맞춤
//  ex) 오른발 32=toe_med, 33=toe_lat
//      왼발  33=toe_med, 32=toe_lat  (물리 위치 그대로, 인덱스 의미만 정렬)
#if FOOT_SIDE == 'R'
constexpr int FSR_PINS[6] = {32, 33, 34, 35, 36, 39};  // 오른발: med, lat 순
#else
constexpr int FSR_PINS[6] = {32, 33, 34, 35, 36, 39};  // 왼발:  쌍 내 swap
#endif
constexpr int NUM_FSR        = 6;
constexpr int FSR_SAMPLES    = 10;      // 채널당 평균 샘플 수 (많을수록 노이즈 감소)
constexpr int FSR_ADC_MAX    = 4095;    // 12비트 ADC
constexpr float FSR_VREF     = 3.3f;
constexpr int   FSR_GND_THRESH    = 2000;  // 접지 판정 임계값 (구역 합계)
constexpr float IMU_LIFTOFF_DPS   = 30.0f; // TOE_OFF 확인용 각속도 임계값 (gy)

// ── IMU (MPU6050) ─────────────────────────────────────
constexpr int     IMU_SDA_PIN = 21;
constexpr int     IMU_SCL_PIN = 22;
constexpr uint8_t IMU_ADDR    = 0x68;

// ── 샘플링 주기 & FreeRTOS ────────────────────────────
constexpr int SENSOR_HZ         = 50;
constexpr int SENSOR_PERIOD_MS  = 1000 / SENSOR_HZ;  // 20ms(1000ms / 50)
constexpr int SENSOR_TASK_STACK = 4096;
constexpr int BLE_TASK_STACK    = 4096;
constexpr int SENSOR_TASK_PRIO  = 2;
constexpr int BLE_TASK_PRIO     = 1;
constexpr int SENSOR_TASK_CORE  = 1;   // 센서는 Core 1
constexpr int BLE_TASK_CORE     = 0;   // BLE 스택과 같은 Core 0

// ── BLE UUID ──────────────────────────────────────────
#define BLE_SVC_UUID       "4FAFC201-1FB5-459E-8FCC-C5C9C331914B"
#define BLE_CHAR_DATA_UUID "BEB5483E-36E1-4688-B7F5-EA07361B26A8"
#define BLE_CHAR_CFG_UUID  "BEB5483F-36E1-4688-B7F5-EA07361B26A8"
