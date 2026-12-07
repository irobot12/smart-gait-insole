# Smart Gait Insole

A low-cost pressure-sensing insole that detects how you land when you walk or run (heel, midfoot or forefoot strike) and coaches you in real time through a phone app.

ESP32 firmware reads 6 force-sensitive resistors and an IMU at 50 Hz, runs a gait-phase state machine on the device, and streams compact 32-byte packets over BLE to a Flutter app that shows a live pressure map, logs sessions and gives spoken feedback.

> Built as a capstone design project by the university startup club **일단뛰어보죠**. Awarded the Minister of Education Award (U300+ growth stage).

## Repository layout

```
firmware/   ESP32 firmware (PlatformIO, Arduino framework, NimBLE)
app/        Flutter app (Android / iOS)
```

## Hardware

| Part | Notes |
|---|---|
| ESP32 DevKit | Dual-core; sensors on Core 1, BLE on Core 0 |
| 6 × FSR 402 | 2 per zone (toe / mid / heel), medial + lateral |
| 6 × 1 kΩ pull-down | Placed at the FSR terminals to cut high-impedance noise |
| MPU-6050 IMU | I²C, SDA = GPIO 21, SCL = GPIO 22 |
| USB power bank | Supplies the ESP32 |

FSRs connect directly to ADC1 pins (GPIO 32, 33, 34, 35, 36, 39), so the ADC keeps working while BLE is on. No multiplexer is used.

```
Index:  [0][1] = toe   [2][3] = mid   [4][5] = heel
        even = medial (big-toe side), odd = lateral
```

## Firmware

### Signal pipeline (per sensor, every 20 ms)

1. **Median-gated averaging**: 10 ADC samples are sorted, and samples more than 300 counts from the median are dropped before averaging. This rejects contact-resistance spikes typical of FSRs.
2. **Baseline subtraction**: each sensor's unloaded offset is removed.
3. **Frame jump limit**: a jump larger than 400 counts from the previous value is applied at half strength.
4. **EMA filter**: α = 0.3.
5. **Noise gate**: values ≤ 50 are set to 0.

### Two-step calibration (stored in NVS)

1. Foot lifted for 5 s: per-sensor baseline.
2. Standing still for 5 s: each zone's contact threshold is set to 35% of its standing load, with a floor value.

Calibration runs once on first boot and is saved to flash. The app can trigger it again over BLE.

### Gait detection

The state machine moves through `SWING → {HEEL | MID | FOREFOOT}_STRIKE → FOOT_FLAT → TOE_OFF`.

- **Contact confirmation**: a zone must stay above its threshold for several consecutive frames, which filters out "ghost" contacts.
- **Airborne guard**: while the IMU angular rate exceeds 30 °/s (plus a 60 ms hold), all contacts are ignored because the foot is swinging.
- **Heel strike**: confirmed by timing alone once heel contact lasts more than 5 ms. A 40 ms grace window gives the heel priority if it registers slightly late.
- **Forefoot vs. midfoot**: if the first-contact times differ by more than 30 ms, the earlier zone wins. Otherwise the decision waits until the foot is flat and uses the toe pressure ratio (> 0.45 means forefoot).
- **IMU metrics**: landing impact is the acceleration magnitude √(ay² + az²) at strike, and wobble is the standard deviation of gy over a sliding window. Both are independent of mounting orientation.

### BLE protocol

| Item | UUID | Property |
|---|---|---|
| Service | `4FAFC201-1FB5-459E-8FCC-C5C9C331914B` | — |
| Data | `BEB5483E-36E1-4688-B7F5-EA07361B26A8` | Notify (32-byte packet) |
| Config | `BEB5483F-36E1-4688-B7F5-EA07361B26A8` | Write (`0x01` = recalibrate) |

Device names are `SmartInsole-L` and `SmartInsole-R`.

```c
struct __attribute__((packed)) BlePacket {   // 32 bytes
    uint8_t  foot;      // 0 = left, 1 = right
    uint8_t  seq;       // rolling sequence
    uint32_t t;         // millis()
    uint16_t fsr[6];    // filtered ADC 0–4095
    int16_t  ay, az;    // accel, mg
    int16_t  gx, gy;    // gyro, 0.1 °/s
    uint8_t  phase;     // GaitPhase
    uint8_t  flags;     // bit0 toe, bit1 mid, bit2 heel contact
    uint16_t impact;    // landing impact × 100 (g)
    uint16_t wobble;    // gyro std-dev × 10 (°/s)
};
```

### Build and flash

```bash
cd firmware
# Set FOOT_SIDE ('L' or 'R') and BLE_DEVICE_NAME in include/core/config.h
pio run -t upload
pio device monitor        # 115200 baud
```

## App

The Flutter app uses `flutter_blue_plus`, `fl_chart`, `flutter_tts` and `provider`.

- Connects to both insoles at once, with a left/right swap option
- Live pressure map, gait phase and left/right balance
- Guided calibration and recalibration over BLE
- Session recording with heel / mid / forefoot strike counts and step count
- Spoken Korean coaching for hard landings, heel striking and left/right imbalance

```bash
cd app
flutter pub get
flutter run
```

## Roadmap

- Pronation and supination from IMU roll angle, once the IMU mount is fixed
- Battery power with a LiPo cell and boost converter
- Packaging the FSR filter and gait state machine as a reusable PlatformIO library

## License

MIT. See [LICENSE](LICENSE).
