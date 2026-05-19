import 'dart:async';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import '../app_state.dart';
import '../constants.dart';

class BluetoothService {
  static final BluetoothService _instance = BluetoothService._internal();
  factory BluetoothService() => _instance;
  BluetoothService._internal();

  final _appState = AppState();
  final _ble = FlutterReactiveBle();

  StreamSubscription? _scanSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _notifySubscription;

  final _crashController = StreamController<bool>.broadcast();
  final _statusController = StreamController<String>.broadcast();

  Stream<bool> get onCrashDetected => _crashController.stream;
  Stream<String> get onStatusChanged => _statusController.stream;

  bool _connected = false;
  bool _crashInProgress = false;
  bool get isConnected => _connected;

  static const String _serviceUuid =
      '12345678-1234-1234-1234-123456789012';
  static const String _characteristicUuid =
      '87654321-4321-4321-4321-210987654321';

  Future<List<DiscoveredDevice>> scanDevices() async {
    final devices = <DiscoveredDevice>[];
    final completer = Completer<List<DiscoveredDevice>>();

    _scanSubscription = _ble.scanForDevices(
      withServices: [],
      scanMode: ScanMode.lowLatency,
    ).listen((device) {
      if (!devices.any((d) => d.id == device.id)) {
        devices.add(device);
      }
    }, onError: (_) {
      if (!completer.isCompleted) completer.complete(devices);
    });

    await Future.delayed(const Duration(seconds: 4));
    await _scanSubscription?.cancel();
    if (!completer.isCompleted) completer.complete(devices);

    return completer.future;
  }

  Future<bool> connect(DiscoveredDevice device) async {
    try {
      _statusController.add('Connecting to ${device.name}...');
      final completer = Completer<bool>();

      _connectionSubscription = _ble.connectToDevice(id: device.id).listen(
        (update) async {
          if (update.connectionState == DeviceConnectionState.connected) {
            _connected = true;
            _appState.setConnected(device.name);
            _statusController.add('Connected');
            _listenForCrash(device.id);
            if (!completer.isCompleted) completer.complete(true);
          } else if (update.connectionState ==
              DeviceConnectionState.disconnected) {
            _connected = false;
            _appState.setDisconnected();
            _statusController.add('Disconnected');
            if (!completer.isCompleted) completer.complete(false);
          }
        },
        onError: (_) {
          _statusController.add('Connection failed');
          if (!completer.isCompleted) completer.complete(false);
        },
      );

      return completer.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  void _listenForCrash(String deviceId) {
    final characteristic = QualifiedCharacteristic(
      serviceId: Uuid.parse(_serviceUuid),
      characteristicId: Uuid.parse(_characteristicUuid),
      deviceId: deviceId,
    );

    _notifySubscription =
        _ble.subscribeToCharacteristic(characteristic).listen((data) async {
      final message = String.fromCharCodes(data).trim();

      if (message == kCrashSignal && !_crashInProgress) {
        _crashInProgress = true;
        _appState.setCrashSensors();
        _crashController.add(true);

        await Future.delayed(const Duration(seconds: 45));
        _crashInProgress = false;
        _appState.resetSensors();
      }
    });
  }

  Future<void> disconnect() async {
    await _notifySubscription?.cancel();
    await _connectionSubscription?.cancel();
    await _scanSubscription?.cancel();
    _connected = false;
    _crashInProgress = false;
    _appState.setDisconnected();
    _statusController.add('Disconnected');
  }

  void dispose() {
    disconnect();
    _crashController.close();
    _statusController.close();
  }
}
