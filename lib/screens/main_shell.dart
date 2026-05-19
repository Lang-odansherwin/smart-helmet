import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../constants.dart';
import '../services/alert_service.dart';
import '../services/bluetooth_service.dart';
import '../services/gps_service.dart';
import 'contacts_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

typedef EscalationSender = Future<EmergencyEscalationReport> Function({
  DeliveryUpdate? onDeliveryUpdate,
  StatusUpdate? onStatusUpdate,
});

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  final _btService = BluetoothService();
  final _alertService = AlertService();
  final _gpsService = GPSService();
  final _appState = AppState();
  StreamSubscription? _crashSub;
  Timer? _sensorTimer;
  Timer? _queueRetryTimer;

  final _screens = const [
    HomeScreen(),
    HistoryScreen(),
    ContactsScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _gpsService.requestPermission();
    _alertService.retryQueuedAlerts();
    _listenForCrash();
    _startSensorSimulation();
    _queueRetryTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _alertService.retryQueuedAlerts(),
    );
  }

  void _listenForCrash() {
    _crashSub = _btService.onCrashDetected.listen((_) {
      if (mounted) _showCrashDialog();
    });
  }

  void _startSensorSimulation() {
    _sensorTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted) return;
      if (_appState.helmetConnected && _appState.impactLevel != 'HIGH') {
        final t = DateTime.now().millisecondsSinceEpoch;
        final accel = ((t % 200) / 100 - 1).clamp(-2.0, 2.0).toDouble();
        final gyro = ((t % 1000) / 50 - 10).clamp(-20.0, 20.0).toDouble();
        _appState.updateSensors(
          double.parse(accel.toStringAsFixed(2)),
          double.parse(gyro.toStringAsFixed(1)),
          'None',
        );
      }
    });
  }

  void _showCrashDialog() {
    final activationTime = DateTime.now();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => CrashCountdownDialog(
        delay: 10,
        title: 'Crash Detected',
        onDismiss: () {
          _appState.resetSensors();
          _appState.addHistory(AlertRecord(
            title: 'Emergency Alert Cancelled',
            subtitle: 'Accidental alarm confirmed before escalation',
            type: 'test',
          ));
        },
        onSend: ({
          DeliveryUpdate? onDeliveryUpdate,
          StatusUpdate? onStatusUpdate,
        }) async {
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
                ? 'Crash Detected - Alert Queued'
                : 'Crash Detected - Alert Sent',
            subtitle:
                '${_gpsService.locationString} - ${report.results.length} recipients',
            type: 'crash',
          ));
          return report;
        },
      ),
    );
  }

  @override
  void dispose() {
    _crashSub?.cancel();
    _sensorTimer?.cancel();
    _queueRetryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: kRed),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: kRed),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people, color: kRed),
            label: 'Contacts',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: kRed),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class CrashCountdownDialog extends StatefulWidget {
  final int delay;
  final String title;
  final VoidCallback onDismiss;
  final EscalationSender onSend;

  const CrashCountdownDialog({
    super.key,
    required this.delay,
    required this.title,
    required this.onDismiss,
    required this.onSend,
  });

  @override
  State<CrashCountdownDialog> createState() => _CrashCountdownDialogState();
}

class _CrashCountdownDialogState extends State<CrashCountdownDialog> {
  late int _count;
  Timer? _timer;
  final _alertService = AlertService();
  final Map<String, AlertDeliveryResult> _delivery = {};
  String _statusText = 'Loud alarm active. Cancel within 10 seconds.';
  bool _isSending = false;
  bool _isComplete = false;

  @override
  void initState() {
    super.initState();
    _count = widget.delay;
    _alertService.startEmergencyAlarm();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _count--);
      if (_count <= 0) {
        _timer?.cancel();
        _escalate();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _alertService.stopEmergencyAlarm();
    super.dispose();
  }

  Future<void> _cancelAlert() async {
    _timer?.cancel();
    await _alertService.stopEmergencyAlarm();
    if (!mounted) return;
    Navigator.pop(context);
    widget.onDismiss();
  }

  Future<void> _escalate() async {
    if (_isSending || _isComplete) return;
    await _alertService.stopEmergencyAlarm();
    setState(() {
      _isSending = true;
      _statusText = 'Sending emergency notifications...';
    });

    final report = await widget.onSend(
      onStatusUpdate: (message) {
        if (!mounted) return;
        setState(() => _statusText = message);
      },
      onDeliveryUpdate: (result) {
        if (!mounted) return;
        setState(() => _delivery[result.contact.phone] = result);
      },
    );

    if (!mounted) return;
    setState(() {
      _isSending = false;
      _isComplete = true;
      _statusText = report.hasFailures
          ? 'Some alerts were queued for retry.'
          : 'Emergency Alert Sent Successfully';
    });
  }

  Color _statusColor(AlertDeliveryStatus status) {
    switch (status) {
      case AlertDeliveryStatus.sent:
        return kGreen;
      case AlertDeliveryStatus.queued:
      case AlertDeliveryStatus.retrying:
        return kAmber;
      case AlertDeliveryStatus.failed:
        return kRed;
      case AlertDeliveryStatus.sending:
        return kBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentPadding: EdgeInsets.zero,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: const BoxDecoration(
              color: kRed,
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Column(children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.white, size: 44),
              const SizedBox(height: 6),
              Text(
                widget.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              if (!_isComplete) ...[
                Text(
                  '$_count',
                  style: const TextStyle(
                    fontSize: 58,
                    fontWeight: FontWeight.w500,
                    color: kRed,
                    height: 1,
                  ),
                ),
                const Text(
                  'seconds until emergency alert',
                  style: TextStyle(fontSize: 12, color: kGray),
                ),
              ] else
                const Icon(Icons.check_circle, color: kGreen, size: 52),
              const SizedBox(height: 14),
              Text(
                _statusText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: kGray,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              if (_delivery.isNotEmpty) ...[
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: ListView(
                    shrinkWrap: true,
                    children: _delivery.values.map((result) {
                      final time = result.timeSent == null
                          ? '--'
                          : TimeOfDay.fromDateTime(result.timeSent!)
                              .format(context);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Icon(
                            Icons.sms_outlined,
                            size: 16,
                            color: _statusColor(result.status),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  result.contact.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '${result.statusLabel} - $time',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _statusColor(result.status),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
                ),
                child: Row(children: [
                  const Icon(Icons.location_pin, size: 16, color: kGray),
                  const SizedBox(width: 6),
                  const Text(
                    'Location',
                    style: TextStyle(fontSize: 13, color: kGray),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      GPSService().locationString,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              if (_isComplete)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                )
              else
                Column(children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isSending ? null : _cancelAlert,
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('End Alarm - Accidental'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSending ? null : _cancelAlert,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Cancel Alert'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isSending
                            ? null
                            : () {
                                _timer?.cancel();
                                _escalate();
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(_isSending ? 'Sending...' : 'Send Now'),
                      ),
                    ),
                  ]),
                ]),
            ]),
          ),
        ],
      ),
    );
  }
}
