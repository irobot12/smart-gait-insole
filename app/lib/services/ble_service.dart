import 'dart:async';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter/foundation.dart';
import '../models/insole_data.dart';

const _svcUuid  = '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
const _dataUuid = 'beb5483e-36e1-4688-b7f5-ea07361b26a8';
const _cfgUuid  = 'beb5483f-36e1-4688-b7f5-ea07361b26a8';

enum BleStatus { idle, scanning, connecting, connected, error }

class InsoleConnection {
  final BluetoothDevice device;
  final String foot;
  StreamSubscription? _notifySub;
  StreamSubscription? _stateSub;
  BluetoothCharacteristic? cfgChr;
  InsoleConnection(this.device, this.foot);
  void cancel() {
    _notifySub?.cancel();
    _stateSub?.cancel();
  }
}

class BleService extends ChangeNotifier {
  BleStatus _status = BleStatus.idle;
  String _statusMsg = '';
  InsoleData _leftData  = InsoleData.empty('L');
  InsoleData _rightData = InsoleData.empty('R');

  final Map<String, InsoleConnection> _connections = {};
  final Set<String> _connecting = {}; // 연결 시도 중인 device ID
  StreamSubscription? _scanSub;

  bool _swapped = false;

  BleStatus get status     => _status;
  String get statusMsg     => _statusMsg;
  InsoleData get leftData  => _swapped ? _rightData : _leftData;
  InsoleData get rightData => _swapped ? _leftData  : _rightData;
  bool get isConnected     => _connections.isNotEmpty;
  bool get isSwapped       => _swapped;

  void toggleSwap() {
    _swapped = !_swapped;
    notifyListeners();
  }

  String get connectionLabel {
    final count = _connections.length;
    if (count == 0) return '연결 없음';
    if (count == 1) return '${_connections.values.first.foot == 'L' ? '왼' : '오른'}발 연결됨';
    return '양발 연결됨';
  }

  void _setStatus(BleStatus s, [String msg = '']) {
    _status = s;
    _statusMsg = msg;
    notifyListeners();
  }

  Future<void> startScan() async {
    if (_status == BleStatus.scanning) return;
    _setStatus(BleStatus.scanning, '인솔 스캔 중...');

    await FlutterBluePlus.stopScan();
    _scanSub?.cancel();

    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        final name = r.device.platformName;
        final id   = r.device.remoteId.str;
        if ((name == 'SmartInsole-L' || name == 'SmartInsole-R') &&
            !_connections.containsKey(id) &&
            !_connecting.contains(id)) {
          final foot = name.contains('-L') ? 'L' : 'R';
          _connecting.add(id);
          _connect(r.device, foot);
        }
      }
    });

    // 스캔 타임아웃 없이 계속 — 두 기기 다 연결되면 수동 중지
    await FlutterBluePlus.startScan();

    // 15초 후 자동 중지
    Future.delayed(const Duration(seconds: 15), () {
      FlutterBluePlus.stopScan();
      if (!isConnected) _setStatus(BleStatus.idle, '기기를 찾지 못했어요');
    });
  }

  Future<void> _connect(BluetoothDevice device, String foot) async {
    try {
      await device.connect(timeout: const Duration(seconds: 10));

      final conn = InsoleConnection(device, foot);
      _connections[device.remoteId.str] = conn;
      _connecting.remove(device.remoteId.str);

      conn._stateSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _connections.remove(device.remoteId.str);
          conn.cancel();
          final label = foot == 'L' ? '왼발' : '오른발';
          _setStatus(
            _connections.isEmpty ? BleStatus.idle : BleStatus.connected,
            '$label 연결 끊김',
          );
        }
      });

      final services = await device.discoverServices();
      for (final svc in services) {
        if (svc.uuid.str.toLowerCase() == _svcUuid) {
          for (final chr in svc.characteristics) {
            if (chr.uuid.str.toLowerCase() == _dataUuid) {
              await chr.setNotifyValue(true);
              conn._notifySub = chr.onValueReceived.listen((bytes) {
                _onPacket(bytes, foot);
              });
            } else if (chr.uuid.str.toLowerCase() == _cfgUuid) {
              conn.cfgChr = chr;
            }
          }
        }
      }

      final count = _connections.length;
      _setStatus(
        BleStatus.connected,
        count == 2 ? '양발 연결됨' : '${foot == 'L' ? '왼발' : '오른발'} 연결됨',
      );

      // 양발 다 연결됐으면 스캔 중지
      if (count >= 2) FlutterBluePlus.stopScan();

    } catch (e) {
      _connecting.remove(device.remoteId.str);
      _setStatus(
        _connections.isEmpty ? BleStatus.error : BleStatus.connected,
        '${foot == 'L' ? '왼발' : '오른발'} 연결 실패',
      );
    }
  }

  void _onPacket(List<int> bytes, String foot) {
    try {
      final data = InsoleData.fromBytes(bytes);
      if (foot == 'L') {
        _leftData = data;
      } else {
        _rightData = data;
      }
      notifyListeners();
    } catch (_) {}
  }

  // 양쪽 인솔에 재캘리브레이션 요청 전송 (CFG 특성에 0x01 write)
  Future<void> requestRecalibration() async {
    for (final conn in _connections.values) {
      final chr = conn.cfgChr;
      if (chr != null) {
        try {
          await chr.write([0x01], withoutResponse: false);
        } catch (_) {}
      }
    }
  }

  Future<void> disconnect() async {
    await FlutterBluePlus.stopScan();
    _scanSub?.cancel();
    for (final conn in _connections.values) {
      await conn.device.disconnect();
      conn.cancel();
    }
    _connections.clear();
    _connecting.clear();
    _setStatus(BleStatus.idle, '연결 해제됨');
  }
}
