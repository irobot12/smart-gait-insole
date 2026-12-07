#pragma once
#include "core/data_struct.h"
#include <NimBLEDevice.h>

class BleServer {
public:
    void begin(const char* name);
    bool isConnected() const;
    void sendFrame(const SensorFrame& frame);

    // 앱에서 CFG 특성에 0x01을 쓰면 true — 재캘리브레이션 요청을 1회 소비
    bool consumeRecalRequest();

private:
    NimBLECharacteristic* _dataChr   = nullptr;
    bool                  _connected = false;
    volatile bool         _recalRequested = false;

    void buildPacket(const SensorFrame& frame, BlePacket& pkt) const;

    // NimBLE 콜백을 내부 클래스로 캡슐화
    class ConnCb : public NimBLEServerCallbacks {
    public:
        explicit ConnCb(BleServer& owner) : _owner(owner) {}
        void onConnect(NimBLEServer* s)    override;
        void onDisconnect(NimBLEServer* s) override;
    private:
        BleServer& _owner;
    };

    class CfgCb : public NimBLECharacteristicCallbacks {
    public:
        explicit CfgCb(BleServer& owner) : _owner(owner) {}
        void onWrite(NimBLECharacteristic* c) override;
    private:
        BleServer& _owner;
    };
};
