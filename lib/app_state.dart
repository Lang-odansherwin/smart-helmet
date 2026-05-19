import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AlertRecord {
  final String title;
  final String subtitle;
  final String type; // 'crash' or 'test'
  final DateTime time;

  AlertRecord({
    required this.title,
    required this.subtitle,
    required this.type,
    DateTime? time,
  }) : time = time ?? DateTime.now();
}

class AppState extends ChangeNotifier {
  // Singleton
  static final AppState _instance = AppState._internal();
  factory AppState() => _instance;
  AppState._internal();

  // ─── Helmet connection ────────────────────────────────────────────────────
  bool _helmetConnected = false;
  String _helmetDeviceName = '';
  int _batteryLevel = 0;

  bool get helmetConnected => _helmetConnected;
  String get helmetDeviceName => _helmetDeviceName;
  int get batteryLevel => _batteryLevel;

  void setConnected(String name) {
    _helmetConnected = true;
    _helmetDeviceName = name;
    _batteryLevel = 87;
    notifyListeners();
  }

  void setDisconnected() {
    _helmetConnected = false;
    _helmetDeviceName = '';
    _batteryLevel = 0;
    _accelVal = 0;
    _gyroVal = 0;
    _impactLevel = 'None';
    notifyListeners();
  }

  // ─── Sensor readings ──────────────────────────────────────────────────────
  double _accelVal = 0;
  double _gyroVal = 0;
  String _impactLevel = 'None';

  double get accelVal => _accelVal;
  double get gyroVal => _gyroVal;
  String get impactLevel => _impactLevel;

  void updateSensors(double accel, double gyro, String impact) {
    _accelVal = accel;
    _gyroVal = gyro;
    _impactLevel = impact;
    notifyListeners();
  }

  void setCrashSensors() {
    _accelVal = 8.4;
    _gyroVal = 312;
    _impactLevel = 'HIGH';
    notifyListeners();
  }

  void resetSensors() {
    _impactLevel = 'None';
    notifyListeners();
  }

  // ─── Alert history ────────────────────────────────────────────────────────
  final List<AlertRecord> _history = [
    AlertRecord(
      title: 'Crash Detected — Alert Sent',
      subtitle: 'Baguio City · Emergency notified',
      type: 'crash',
      time: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    AlertRecord(
      title: 'Test Alert — Cancelled',
      subtitle: 'Simulation mode · User dismissed',
      type: 'test',
      time: DateTime.now().subtract(const Duration(days: 1)),
    ),
    AlertRecord(
      title: 'Crash Detected — Alert Sent',
      subtitle: 'Session Road · Police + Hospital',
      type: 'crash',
      time: DateTime.now().subtract(const Duration(days: 5)),
    ),
  ];

  List<AlertRecord> get history => List.unmodifiable(_history);

  void addHistory(AlertRecord record) {
    _history.insert(0, record);
    _saveHistory();
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    _saveHistory();
    notifyListeners();
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _history.map((r) => jsonEncode({
      'title': r.title,
      'subtitle': r.subtitle,
      'type': r.type,
      'time': r.time.toIso8601String(),
    })).toList();
    await prefs.setStringList('history', data);
  }

  Future<void> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList('history') ?? [];
    _history.clear();
    _history.addAll(data.map((e) {
      final m = jsonDecode(e);
      return AlertRecord(
        title: m['title'],
        subtitle: m['subtitle'],
        type: m['type'],
        time: DateTime.parse(m['time']),
      );
    }));
    notifyListeners();
  }

  // ─── Settings ─────────────────────────────────────────────────────────────
  bool crashDetectionEnabled = true;
  bool notifyHospital = true;
  bool notifyPolice = true;
  bool notifyContacts = true;
  bool shareGPS = true;
  int alertDelay = 10;
  String riderMode = 'Motorcycle';

  void updateSettings({
    bool? crashDetection,
    bool? hospital,
    bool? police,
    bool? contacts,
    bool? gps,
    int? delay,
    String? mode,
  }) {
    if (crashDetection != null) crashDetectionEnabled = crashDetection;
    if (hospital != null) notifyHospital = hospital;
    if (police != null) notifyPolice = police;
    if (contacts != null) notifyContacts = contacts;
    if (gps != null) shareGPS = gps;
    if (delay != null) alertDelay = delay;
    if (mode != null) riderMode = mode;
    notifyListeners();
  }
}
