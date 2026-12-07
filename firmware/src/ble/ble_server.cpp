#include "ble/ble_server.h"
#include "core/config.h"
#include <Arduino.h>

// ── 연결 콜백 ─────────────────────────────────────────

void BleServer::ConnCb::onConnect(NimBLEServer* s) {
    _owner._connected = true;
    Serial.println("[BLE] 클라이언트 연결됨");
}

void BleServer::ConnCb::onDisconnect(NimBLEServer* s) {
    _owner._connected = false;
    Serial.println("[BLE] 클라이언트 연결 끊김 — 재시작");
    NimBLEDevice::getAdvertising()->start();
}

// ── CFG 쓰기 콜백: 0x01 = 재캘리브레이션 요청 ──────────

void BleServer::CfgCb::onWrite(NimBLECharacteristic* c) {
    const std::string& v = c->getValue();
    if (!v.empty() && uint8_t(v[0]) == 0x01) {
        _owner._recalRequested = true;
        Serial.println("[BLE] 재캘리브레이션 요청 수신");
    }
}

// ── 초기화 ────────────────────────────────────────────

void BleServer::begin(const char* name) {
    NimBLEDevice::init(name);

    // MTU 64: BlePacket(32) + ATT 헤더(3) 충분히 수용
    NimBLEDevice::setMTU(64);

    NimBLEServer* srv = NimBLEDevice::createServer();
    srv->setCallbacks(new ConnCb(*this));

    NimBLEService* svc = srv->createService(BLE_SVC_UUID);

    // DATA: 센서 프레임을 앱으로 push (NOTIFY)
    _dataChr = svc->createCharacteristic(BLE_CHAR_DATA_UUID, NIMBLE_PROPERTY::NOTIFY);

    // CFG: 앱에서 설정 전송용 — 0x01 쓰면 재캘리브레이션 트리거
    NimBLECharacteristic* cfgChr = svc->createCharacteristic(BLE_CHAR_CFG_UUID, NIMBLE_PROPERTY::WRITE);
    cfgChr->setCallbacks(new CfgCb(*this));

    svc->start();

    NimBLEAdvertising* adv = NimBLEDevice::getAdvertising();
    adv->addServiceUUID(BLE_SVC_UUID);
    adv->setScanResponse(true);
    adv->start();

    Serial.printf("[BLE] '%s' 광고 시작\n", name);
}

// ── 프레임 전송 ───────────────────────────────────────

bool BleServer::isConnected() const {
    return _connected;
}

bool BleServer::consumeRecalRequest() {
    if (!_recalRequested) return false;
    _recalRequested = false;
    return true;
}

void BleServer::sendFrame(const SensorFrame& frame) {
    if (!_connected || !_dataChr) return;

    BlePacket pkt;
    buildPacket(frame, pkt);
    _dataChr->setValue(reinterpret_cast<uint8_t*>(&pkt), sizeof(pkt));
    _dataChr->notify();
}

// ── SensorFrame → BlePacket 변환 ─────────────────────

void BleServer::buildPacket(const SensorFrame& frame, BlePacket& pkt) const {
    pkt.foot = (frame.foot == 'L') ? 0 : 1;
    pkt.seq  = frame.seq;
    pkt.t    = frame.fsr.timestamp;

    for (int i = 0; i < 6; i++) pkt.fsr[i] = frame.fsr.raw[i];

    // float → int16 압축 (BLE 대역폭 절약)
    pkt.ay = int16_t(frame.imu.ay * 1000.0f);
    pkt.az = int16_t(frame.imu.az * 1000.0f);
    pkt.gx = int16_t(frame.imu.gx * 10.0f);
    pkt.gy = int16_t(frame.imu.gy * 10.0f);

    pkt.phase = uint8_t(frame.state.phase);
    pkt.flags = (frame.state.toeContact  ? 0x01 : 0)
              | (frame.state.midContact  ? 0x02 : 0)
              | (frame.state.heelContact ? 0x04 : 0);

    pkt.impact = uint16_t(frame.state.impactG * 100.0f);
    pkt.wobble = uint16_t(frame.state.wobble  * 10.0f);
}
