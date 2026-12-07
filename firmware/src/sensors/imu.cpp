#include "sensors/imu.h"
#include "core/config.h"
#include <Wire.h>
#include <Arduino.h>

// ── I2C 헬퍼 ─────────────────────────────────────────

void IMUSensor::writeReg(uint8_t reg, uint8_t val) {
    Wire.beginTransmission(IMU_ADDR);
    Wire.write(reg);
    Wire.write(val);
    Wire.endTransmission();
}

void IMUSensor::readRegs(uint8_t reg, uint8_t count, uint8_t* buf) {
    Wire.beginTransmission(IMU_ADDR);
    Wire.write(reg);
    Wire.endTransmission(false);  // repeated start (stop 안 보냄)
    Wire.requestFrom(IMU_ADDR, count);
    for (int i = 0; i < count && Wire.available(); i++) {
        buf[i] = Wire.read();
    }
}

// ── 초기화 ────────────────────────────────────────────

bool IMUSensor::begin() {
    Wire.begin(IMU_SDA_PIN, IMU_SCL_PIN);
    delay(100);  // 전원 안정화 대기

    writeReg(0x6B, 0x00);  // sleep 해제 (초기값이 sleep=1이라 필수)
    writeReg(0x1B, 0x00);  // 각속도 범위 ±250 dps
    writeReg(0x1C, 0x00);  // 가속도 범위 ±2g
    writeReg(0x19, 0x07);  // 샘플레이트 = 1kHz / (7+1) = 125Hz

    // WHO_AM_I 레지스터는 항상 0x68 → 통신 정상 확인
    uint8_t who = 0;
    readRegs(0x75, 1, &who);
    return (who == 0x68);
}

// ── 데이터 읽기 ───────────────────────────────────────

void IMUSensor::read(IMUReading& out) {
    uint8_t buf[14];
    // 0x3B부터 14바이트 연속: ACCEL(6) + TEMP(2) + GYRO(6)
    readRegs(0x3B, 14, buf);

    // 상위 바이트 << 8 | 하위 바이트 → int16
    auto i16 = [](uint8_t hi, uint8_t lo) -> int16_t {
        return int16_t((uint16_t(hi) << 8) | lo);
    };

    out.timestamp = millis();

    // ±2g 범위: LSB 감도 = 16384 LSB/g  (ax 미사용)
    out.ay = i16(buf[2],  buf[3])  / 16384.0f;
    out.az = i16(buf[4],  buf[5])  / 16384.0f;
    // buf[6], buf[7] = 온도 (사용 안 함)

    // ±250 dps 범위: LSB 감도 = 131 LSB/dps  (gz 미사용)
    out.gx = i16(buf[8],  buf[9])  / 131.0f;
    out.gy = i16(buf[10], buf[11]) / 131.0f;
}
