import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';
import '../app_state.dart';
import '../constants.dart';
import '../services/bluetooth_service.dart';

class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key});

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  final _btService = BluetoothService();
  final _appState = AppState();

  List<DiscoveredDevice> _devices = [];
  bool _scanning = false;
  bool _connecting = false;
  String? _connectingTo;
  String _statusMsg = 'Tap "Scan" to find your helmet';

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.bluetoothScan.request();
    await Permission.bluetoothConnect.request();
    await Permission.location.request();
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _statusMsg = 'Scanning for BLE devices...';
      _devices = [];
    });

    final devices = await _btService.scanDevices();
    setState(() {
      _devices = devices;
      _scanning = false;
      _statusMsg = devices.isEmpty
          ? 'No devices found. Make sure helmet is powered on.'
          : 'Found ${devices.length} device(s). Tap CrashHelmet to connect.';
    });
  }

  Future<void> _connect(DiscoveredDevice device) async {
    setState(() {
      _connecting = true;
      _connectingTo = device.id;
      _statusMsg = 'Connecting to ${device.name}...';
    });

    final success = await _btService.connect(device);

    setState(() {
      _connecting = false;
      _connectingTo = null;
      _statusMsg = success
          ? '✓ Connected to ${device.name}'
          : 'Connection failed. Make sure the helmet is powered on.';
    });

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Connected to ${device.name}'),
          backgroundColor: kGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('Pair Helmet',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Status banner
          AppCard(
              child: Row(children: [
            Icon(
              _appState.helmetConnected
                  ? Icons.bluetooth_connected
                  : (_scanning
                      ? Icons.bluetooth_searching
                      : Icons.bluetooth),
              color: _appState.helmetConnected ? kGreen : kBlue,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(_statusMsg,
                    style: const TextStyle(fontSize: 13))),
            if (_scanning)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: kBlue),
              ),
          ])),
          const SizedBox(height: 10),

          // Tip box
          if (!_appState.helmetConnected)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: kAmberLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAmber.withOpacity(0.4)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Before connecting:',
                      style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                          color: kAmber)),
                  SizedBox(height: 6),
                  Text('1. Power on your ESP32-S3 helmet',
                      style:
                          TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('2. Make sure the helmet LED is on',
                      style:
                          TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('3. Tap Scan and look for "CrashHelmet"',
                      style:
                          TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('4. Tap it to connect',
                      style:
                          TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
            ),

          // Connected status
          if (_appState.helmetConnected) ...[
            AppCard(
                child: Column(children: [
              Row(children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: kGreen,
                    boxShadow: [
                      BoxShadow(
                          color: kGreenLight,
                          blurRadius: 4,
                          spreadRadius: 2)
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_appState.helmetDeviceName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14)),
                    const Text('ESP32-S3 · MPU6050 · BLE OK',
                        style:
                            TextStyle(color: kGray, fontSize: 12)),
                  ],
                )),
              ]),
              const SizedBox(height: 12),
              const Row(children: [
                Expanded(child: _SensorOk(label: 'BLE')),
                SizedBox(width: 8),
                Expanded(child: _SensorOk(label: 'MPU6050')),
                SizedBox(width: 8),
                Expanded(child: _SensorOk(label: 'Accel/Gyro')),
              ]),
            ])),
            const SizedBox(height: 12),
            SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Go to Dashboard'),
                )),
            const SizedBox(height: 8),
            SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _btService.disconnect(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kRed,
                    side: const BorderSide(color: kRed),
                    padding:
                        const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Disconnect'),
                )),
          ],

          // Device list
          if (!_appState.helmetConnected) ...[
            const SectionLabel('Available BLE Devices'),
            if (_devices.isEmpty && !_scanning)
              AppCard(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Icon(Icons.bluetooth_disabled,
                          color: Colors.grey.shade400, size: 42),
                      const SizedBox(height: 10),
                      const Text('No devices found',
                          style:
                              TextStyle(color: kGray, fontSize: 14)),
                      const Text(
                          'Make sure helmet is powered on and nearby',
                          style: TextStyle(
                              color: kGray, fontSize: 12),
                          textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              ),
            ..._devices.map((device) {
              final isHelmet = device.name == 'CrashHelmet';
              final isConnectingThis = _connectingTo == device.id;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isHelmet
                        ? kBlue.withOpacity(0.3)
                        : Colors.black12,
                    width: isHelmet ? 1.5 : 0.5,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 4),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isHelmet ? kBlueLight : kGrayLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isHelmet
                          ? Icons.bluetooth
                          : Icons.device_unknown,
                      color: isHelmet ? kBlue : kGray,
                    ),
                  ),
                  title: Text(
                    device.name.isEmpty ? 'Unknown Device' : device.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 14),
                  ),
                  subtitle: Text(device.id,
                      style: const TextStyle(
                          fontSize: 11, color: kGray)),
                  trailing: isConnectingThis
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: kBlue),
                        )
                      : StatusBadge(
                          isHelmet ? 'Tap to connect' : 'Unknown',
                          bg: isHelmet ? kBlueLight : kGrayLight,
                          fg: isHelmet ? kBlue : kGray,
                        ),
                  onTap: (_connecting || !isHelmet)
                      ? null
                      : () => _connect(device),
                ),
              );
            }),
          ],

          const SizedBox(height: 16),
          if (!_appState.helmetConnected)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _scanning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.bluetooth_searching),
                label:
                    Text(_scanning ? 'Scanning...' : 'Scan for Devices'),
                onPressed: _scanning ? null : _scan,
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SensorOk extends StatelessWidget {
  final String label;
  const _SensorOk({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: kBg, borderRadius: BorderRadius.circular(8)),
        child: Column(children: [
          const Text('OK',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: kGreen)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(fontSize: 10, color: kGray)),
        ]),
      );
}