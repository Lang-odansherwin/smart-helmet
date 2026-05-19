import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../constants.dart';
import '../services/alert_service.dart';
import '../services/gps_service.dart';
import 'bluetooth_screen.dart';
import 'main_shell.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _appState = AppState();
  final _alertService = AlertService();
  Timer? _holdTimer;
  bool _alertSent = false;
  double _holdProgress = 0;

  @override
  void initState() {
    super.initState();
    _appState.addListener(_onStateChange);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _appState.removeListener(_onStateChange);
    super.dispose();
  }

  void _onStateChange() {
    if (mounted) setState(() {});
  }

  void _startSosHold() {
    _holdTimer?.cancel();
    setState(() => _holdProgress = 0);
    var ticks = 0;
    _holdTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      ticks++;
      if (!mounted) return;
      setState(() => _holdProgress = ticks / 30);
      if (ticks >= 30) {
        timer.cancel();
        setState(() => _holdProgress = 0);
        _showEmergencyDialog(title: 'Emergency SOS Activated');
      }
    });
  }

  void _cancelSosHold() {
    _holdTimer?.cancel();
    if (mounted) setState(() => _holdProgress = 0);
  }

  void _simulateCrash() {
    if (!_appState.helmetConnected) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BluetoothScreen()),
      );
      return;
    }
    _appState.setCrashSensors();
    _showEmergencyDialog(title: 'Crash Detected', simulation: true);
  }

  Future<void> _showEmergencyDialog({
    required String title,
    bool simulation = false,
  }) async {
    await _alertService.ensureSmsPermission();
    await _alertService.loadContacts();
    if (!mounted) return;

    final activationTime = DateTime.now();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => CrashCountdownDialog(
        delay: 10,
        title: title,
        onDismiss: () {
          _appState.resetSensors();
          _appState.addHistory(AlertRecord(
            title: simulation
                ? 'Test Alert - Cancelled'
                : 'Emergency Alert Cancelled',
            subtitle: 'Accidental alarm confirmed before escalation',
            type: 'test',
          ));
        },
        onSend: ({
          DeliveryUpdate? onDeliveryUpdate,
          StatusUpdate? onStatusUpdate,
        }) async {
          setState(() => _alertSent = true);
          final report = await _alertService.sendEmergencyAlerts(
            notifyHospital: _appState.notifyHospital,
            notifyPolice: _appState.notifyPolice,
            notifyContacts: _appState.notifyContacts,
            activationTime: activationTime,
            onDeliveryUpdate: onDeliveryUpdate,
            onStatusUpdate: onStatusUpdate,
          );
          _appState.addHistory(AlertRecord(
            title: report.hasFailures
                ? 'Emergency Alert Queued'
                : 'Emergency Alert Sent',
            subtitle:
                '${GPSService().locationString} - ${report.results.length} recipients',
            type: simulation ? 'test' : 'crash',
          ));

          Future.delayed(const Duration(seconds: 5), () {
            if (mounted) setState(() => _alertSent = false);
          });
          return report;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: kRed,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'Dashboard',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
          ),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: kRedLight,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: kRed,
                  size: 20,
                ),
              ),
              onPressed: _simulateCrash,
              tooltip: 'Simulate Crash',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_alertSent)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: kGreenLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kGreen, width: 1.5),
              ),
              child: const Row(children: [
                Icon(Icons.check_circle, color: kGreen, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Emergency Alert Sent Successfully',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: kGreenDark,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'Police, hospital, and contacts were notified.',
                        style: TextStyle(color: kGreen, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          _SosHoldButton(
            progress: _holdProgress,
            onHoldStart: _startSosHold,
            onHoldCancel: _cancelSosHold,
          ),
          const SizedBox(height: 10),
          AppCard(child: Column(children: [
            Row(children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _appState.helmetConnected ? kGreen : kGray,
                  boxShadow: [
                    BoxShadow(
                      color: (_appState.helmetConnected ? kGreen : kGray)
                          .withOpacity(0.35),
                      blurRadius: 6,
                      spreadRadius: 2,
                    )
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _appState.helmetConnected
                        ? _appState.helmetDeviceName
                        : 'Helmet Not Connected',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    _appState.helmetConnected
                        ? 'ESP32-S3 - MPU6050 - BLE OK'
                        : 'Tap Connect Helmet below',
                    style: const TextStyle(color: kGray, fontSize: 12),
                  ),
                ],
              )),
              StatusBadge(
                _appState.helmetConnected ? 'Online' : 'Offline',
                bg: _appState.helmetConnected ? kGreenLight : kGrayLight,
                fg: _appState.helmetConnected ? kGreenDark : kGray,
              ),
            ]),
            if (_appState.helmetConnected) ...[
              const SizedBox(height: 12),
              Row(children: [
                SensorChip(
                  value: '${_appState.accelVal.toStringAsFixed(2)}g',
                  label: 'Accelerometer',
                ),
                const SizedBox(width: 8),
                SensorChip(
                  value: '${_appState.gyroVal.toStringAsFixed(1)} deg/s',
                  label: 'Gyroscope',
                ),
                const SizedBox(width: 8),
                SensorChip(
                  value: _appState.impactLevel,
                  label: 'Impact',
                  valueColor: _appState.impactLevel == 'HIGH' ? kRed : null,
                ),
              ]),
            ],
          ])),
          const SizedBox(height: 10),
          AppCard(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('System Status'),
              DividerRow(
                label: 'Bluetooth',
                trailing: StatusBadge(
                  _appState.helmetConnected ? 'Connected' : 'Disconnected',
                  bg: _appState.helmetConnected ? kGreenLight : kAmberLight,
                  fg: _appState.helmetConnected ? kGreenDark : kAmber,
                ),
              ),
              const DividerRow(
                label: 'GPS',
                trailing: StatusBadge('Active', bg: kGreenLight, fg: kGreenDark),
              ),
              DividerRow(
                label: 'Crash Detection',
                trailing: StatusBadge(
                  _appState.helmetConnected ? 'Active' : 'Standby',
                  bg: _appState.helmetConnected ? kGreenLight : kGrayLight,
                  fg: _appState.helmetConnected ? kGreenDark : kGray,
                ),
              ),
              DividerRow(
                label: 'Helmet Battery',
                isLast: true,
                trailing: Text(
                  _appState.helmetConnected
                      ? '${_appState.batteryLevel}%'
                      : '--',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          )),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.car_crash_outlined),
              label: const Text('Simulate Crash Detection'),
              onPressed: _simulateCrash,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF111111),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.bluetooth),
              label: const Text('Connect Helmet'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BluetoothScreen()),
              ).then((_) => setState(() {})),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SosHoldButton extends StatelessWidget {
  final double progress;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldCancel;

  const _SosHoldButton({
    required this.progress,
    required this.onHoldStart,
    required this.onHoldCancel,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onHoldStart(),
      onTapUp: (_) => onHoldCancel(),
      onTapCancel: onHoldCancel,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kRed,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: kRed.withOpacity(0.25),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.warning_amber_rounded,
                color: Colors.white, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hold SOS for 3 seconds',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Starts alarm, then escalates after 10 seconds.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              progress > 0 ? '${(progress * 3).clamp(0, 3).toStringAsFixed(1)}s' : 'SOS',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1),
              minHeight: 6,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ]),
      ),
    );
  }
}
