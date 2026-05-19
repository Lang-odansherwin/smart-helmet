import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gps_service.dart';

typedef DeliveryUpdate = void Function(AlertDeliveryResult result);
typedef StatusUpdate = void Function(String message);

enum AlertDeliveryStatus {
  sending,
  retrying,
  sent,
  queued,
  failed,
}

class AlertService {
  static final AlertService _instance = AlertService._internal();
  factory AlertService() => _instance;
  AlertService._internal();

  static const MethodChannel _platform = MethodChannel('com.smarthelmet/sms');
  static const _contactsKey = 'contacts';
  static const _queuedAlertsKey = 'queuedEmergencyAlerts';
  static const _deviceIdKey = 'deviceId';
  static const _accountIdKey = 'registeredAccountId';
  static const _userNameKey = 'userFullName';

  final _gps = GPSService();
  final List<EmergencyContact> _contacts = [];

  List<EmergencyContact> get contacts => List.unmodifiable(_contacts);

  Future<void> loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList(_contactsKey) ?? [];
    _contacts.clear();

    if (data.isEmpty) {
      _contacts.addAll(_defaultEmergencyServices);
      await _saveContacts();
      return;
    }

    _contacts.addAll(
      data.map((e) => EmergencyContact.fromJson(jsonDecode(e))),
    );
    await _ensureRequiredEmergencyServices();
  }

  Future<void> _saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _contactsKey,
      _contacts.map((c) => jsonEncode(c.toJson())).toList(),
    );
  }

  Future<void> addContact(EmergencyContact contact) async {
    _contacts.add(contact);
    await _saveContacts();
  }

  Future<void> updateContact(
    EmergencyContact oldContact,
    EmergencyContact newContact,
  ) async {
    final index = _contacts.indexOf(oldContact);
    if (index != -1) {
      _contacts[index] = newContact;
      await _saveContacts();
    }
  }

  Future<void> removeContact(EmergencyContact contact) async {
    _contacts.remove(contact);
    await _saveContacts();
  }

  Future<EmergencyEscalationReport> sendEmergencyAlerts({
    bool notifyHospital = true,
    bool notifyPolice = true,
    bool notifyContacts = true,
    String alertStatus = 'SOS alarm escalated automatically',
    DateTime? activationTime,
    DeliveryUpdate? onDeliveryUpdate,
    StatusUpdate? onStatusUpdate,
  }) async {
    await loadContacts();
    await retryQueuedAlerts(
      onDeliveryUpdate: onDeliveryUpdate,
      onStatusUpdate: onStatusUpdate,
    );

    final activatedAt = activationTime ?? DateTime.now();
    await _gps.getCurrentPosition();
    final mapsUrl = _gps.getMapsUrl();
    final prefs = await SharedPreferences.getInstance();
    final userName = await getUserFullName();
    final accountId = await getAccountId();
    final deviceId = await getDeviceId();
    final timestamp = activatedAt.toIso8601String();

    final message = _buildEmergencyMessage(
      userName: userName,
      mapsUrl: mapsUrl,
      timestamp: timestamp,
      alertStatus: alertStatus,
      deviceId: deviceId,
      accountId: accountId,
    );

    final targets = _targets(
      notifyHospital: notifyHospital,
      notifyPolice: notifyPolice,
      notifyContacts: notifyContacts,
    );

    final results = <AlertDeliveryResult>[];
    for (final contact in targets) {
      final sending = AlertDeliveryResult.sending(contact);
      onDeliveryUpdate?.call(sending);
      results.add(sending);

      final result = await _sendWithRetry(
        contact: contact,
        message: message,
        activationTime: activatedAt,
        onDeliveryUpdate: onDeliveryUpdate,
        onStatusUpdate: onStatusUpdate,
      );
      results[results.length - 1] = result;
    }

    final report = EmergencyEscalationReport(
      activationTime: activatedAt,
      userName: userName,
      deviceId: deviceId,
      accountId: accountId,
      alertStatus: alertStatus,
      locationUrl: mapsUrl,
      message: message,
      results: results,
    );

    await prefs.setString(
      'lastEmergencyReport',
      jsonEncode(report.toJson()),
    );
    return report;
  }

  Future<void> retryQueuedAlerts({
    DeliveryUpdate? onDeliveryUpdate,
    StatusUpdate? onStatusUpdate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final queued = prefs.getStringList(_queuedAlertsKey) ?? [];
    if (queued.isEmpty) return;

    final remaining = <String>[];
    for (final item in queued) {
      final pending = QueuedEmergencyAlert.fromJson(jsonDecode(item));
      onStatusUpdate?.call('Retrying Emergency Notification...');
      final contact = pending.contact;
      final result = await _sendSms(contact.phone, pending.message);
      final delivery = result
          ? AlertDeliveryResult.sent(contact, DateTime.now(), 1)
          : AlertDeliveryResult.queued(
              contact,
              DateTime.now(),
              1,
              'Queued retry failed',
            );
      onDeliveryUpdate?.call(delivery);
      if (!result) remaining.add(item);
    }

    await prefs.setStringList(_queuedAlertsKey, remaining);
  }

  Future<String> getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_deviceIdKey);
    if (saved != null && saved.isNotEmpty) return saved;

    final generated = 'SH-${DateTime.now().millisecondsSinceEpoch}';
    await prefs.setString(_deviceIdKey, generated);
    return generated;
  }

  Future<String> getAccountId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_accountIdKey);
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    final deviceId = await getDeviceId();
    await prefs.setString(_accountIdKey, deviceId);
    return deviceId;
  }

  Future<String> getUserFullName() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_userNameKey);
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    return 'SmartHelmet Rider';
  }

  Future<void> saveRiderProfile({
    required String fullName,
    required String accountId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, fullName.trim());
    if (accountId.trim().isNotEmpty) {
      await prefs.setString(_accountIdKey, accountId.trim());
    }
  }

  Future<bool> ensureSmsPermission() async {
    if (!Platform.isAndroid) return false;

    final status = await Permission.sms.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) return false;

    final result = await Permission.sms.request();
    return result.isGranted;
  }

  Future<void> startEmergencyAlarm() async {
    if (!Platform.isAndroid) {
      await SystemSound.play(SystemSoundType.alert);
      return;
    }
    try {
      await _platform.invokeMethod('startAlarm').timeout(
            const Duration(seconds: 2),
          );
    } catch (_) {
      await SystemSound.play(SystemSoundType.alert);
    }
  }

  Future<void> stopEmergencyAlarm() async {
    if (!Platform.isAndroid) return;
    try {
      await _platform.invokeMethod('stopAlarm').timeout(
            const Duration(seconds: 2),
          );
    } catch (_) {
      // Alarm stop failure should never block cancellation.
    }
  }

  Future<AlertDeliveryResult> _sendWithRetry({
    required EmergencyContact contact,
    required String message,
    required DateTime activationTime,
    DeliveryUpdate? onDeliveryUpdate,
    StatusUpdate? onStatusUpdate,
  }) async {
    var attempts = 0;
    String? lastError;
    while (attempts < 2) {
      attempts++;
      if (attempts > 1) {
        final retrying = AlertDeliveryResult.retrying(contact, attempts);
        onStatusUpdate?.call('Retrying Emergency Notification...');
        onDeliveryUpdate?.call(retrying);
        await Future.delayed(const Duration(seconds: 2));
      }

      try {
        final sent = await _sendSms(contact.phone, message);
        if (sent) {
          final result = AlertDeliveryResult.sent(
            contact,
            DateTime.now(),
            attempts,
          );
          onStatusUpdate?.call('Emergency Alert Sent Successfully');
          onDeliveryUpdate?.call(result);
          return result;
        }
        lastError = 'SMS send returned false';
      } catch (e) {
        lastError = e.toString();
      }
    }

    await _queueAlert(
      contact: contact,
      message: message,
      activationTime: activationTime,
    );
    final queued = AlertDeliveryResult.queued(
      contact,
      DateTime.now(),
      attempts,
      lastError ?? 'Unable to send after retry',
    );
    onDeliveryUpdate?.call(queued);
    return queued;
  }

  Future<bool> _sendSms(String phone, String message) async {
    Future<bool> launchSmsComposer() async {
      final encoded = Uri.encodeComponent(message);
      final uri = Uri.parse('sms:$phone?body=$encoded');
      if (await canLaunchUrl(uri)) {
        return launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return false;
    }

    if (!Platform.isAndroid) return launchSmsComposer();

    final hasSmsPermission = await ensureSmsPermission();
    if (!hasSmsPermission) return launchSmsComposer();

    try {
      final sent = await _platform.invokeMethod<bool>(
        'sendSms',
        {'phone': phone, 'message': message},
      ).timeout(const Duration(seconds: 8));
      await Future.delayed(const Duration(seconds: 1));
      return sent ?? false;
    } catch (_) {
      return launchSmsComposer();
    }
  }

  Future<void> _queueAlert({
    required EmergencyContact contact,
    required String message,
    required DateTime activationTime,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final queued = prefs.getStringList(_queuedAlertsKey) ?? [];
    queued.add(jsonEncode(QueuedEmergencyAlert(
      contact: contact,
      message: message,
      activationTime: activationTime,
    ).toJson()));
    await prefs.setStringList(_queuedAlertsKey, queued);
  }

  String _buildEmergencyMessage({
    required String userName,
    required String mapsUrl,
    required String timestamp,
    required String alertStatus,
    required String deviceId,
    required String accountId,
  }) {
    return 'EMERGENCY ALERT: $userName triggered an SOS alarm and did not '
        'cancel within 10 seconds. Immediate assistance may be required. '
        'Current location: $mapsUrl. Please respond immediately.\n\n'
        'User: $userName\n'
        'Timestamp: $timestamp\n'
        'Status: $alertStatus\n'
        'Device ID: $deviceId\n'
        'Account ID: $accountId\n'
        'Coordinates: ${_gps.coordinatesString}';
  }

  List<EmergencyContact> _targets({
    required bool notifyHospital,
    required bool notifyPolice,
    required bool notifyContacts,
  }) {
    return _contacts.where((contact) {
      if (contact.type == 'hospital' && notifyHospital) return true;
      if (contact.type == 'police' && notifyPolice) return true;
      if (contact.type == 'personal' && notifyContacts) return true;
      return false;
    }).toList();
  }

  Future<void> _ensureRequiredEmergencyServices() async {
    var changed = false;
    if (!_contacts.any((c) => c.type == 'hospital')) {
      _contacts.add(_defaultEmergencyServices.firstWhere(
        (c) => c.type == 'hospital',
      ));
      changed = true;
    }
    if (!_contacts.any((c) => c.type == 'police')) {
      _contacts.add(_defaultEmergencyServices.firstWhere(
        (c) => c.type == 'police',
      ));
      changed = true;
    }
    if (changed) await _saveContacts();
  }

  Future<void> callEmergency() async {
    final uri = Uri.parse('tel:911');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> openMaps() async {
    final url = _gps.getMapsUrl();
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

const _defaultEmergencyServices = [
  EmergencyContact(
    name: 'Baguio General Hospital',
    phone: '+63744423541',
    type: 'hospital',
  ),
  EmergencyContact(
    name: 'Baguio City Police',
    phone: '911',
    type: 'police',
  ),
];

class EmergencyContact {
  final String name;
  final String phone;
  final String type;

  const EmergencyContact({
    required this.name,
    required this.phone,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'type': type,
      };

  factory EmergencyContact.fromJson(Map<String, dynamic> json) =>
      EmergencyContact(
        name: json['name'],
        phone: json['phone'],
        type: json['type'],
      );
}

class AlertDeliveryResult {
  final EmergencyContact contact;
  final AlertDeliveryStatus status;
  final DateTime? timeSent;
  final int attempts;
  final String? error;

  const AlertDeliveryResult({
    required this.contact,
    required this.status,
    this.timeSent,
    this.attempts = 0,
    this.error,
  });

  factory AlertDeliveryResult.sending(EmergencyContact contact) =>
      AlertDeliveryResult(
        contact: contact,
        status: AlertDeliveryStatus.sending,
      );

  factory AlertDeliveryResult.retrying(
    EmergencyContact contact,
    int attempts,
  ) =>
      AlertDeliveryResult(
        contact: contact,
        status: AlertDeliveryStatus.retrying,
        attempts: attempts,
      );

  factory AlertDeliveryResult.sent(
    EmergencyContact contact,
    DateTime timeSent,
    int attempts,
  ) =>
      AlertDeliveryResult(
        contact: contact,
        status: AlertDeliveryStatus.sent,
        timeSent: timeSent,
        attempts: attempts,
      );

  factory AlertDeliveryResult.queued(
    EmergencyContact contact,
    DateTime timeSent,
    int attempts,
    String error,
  ) =>
      AlertDeliveryResult(
        contact: contact,
        status: AlertDeliveryStatus.queued,
        timeSent: timeSent,
        attempts: attempts,
        error: error,
      );

  bool get isSuccessful => status == AlertDeliveryStatus.sent;

  String get statusLabel {
    switch (status) {
      case AlertDeliveryStatus.sending:
        return 'Sending';
      case AlertDeliveryStatus.retrying:
        return 'Retrying';
      case AlertDeliveryStatus.sent:
        return 'Sent';
      case AlertDeliveryStatus.queued:
        return 'Queued';
      case AlertDeliveryStatus.failed:
        return 'Failed';
    }
  }

  Map<String, dynamic> toJson() => {
        'contact': contact.toJson(),
        'status': status.name,
        'timeSent': timeSent?.toIso8601String(),
        'attempts': attempts,
        'error': error,
      };
}

class EmergencyEscalationReport {
  final DateTime activationTime;
  final String userName;
  final String deviceId;
  final String accountId;
  final String alertStatus;
  final String locationUrl;
  final String message;
  final List<AlertDeliveryResult> results;

  const EmergencyEscalationReport({
    required this.activationTime,
    required this.userName,
    required this.deviceId,
    required this.accountId,
    required this.alertStatus,
    required this.locationUrl,
    required this.message,
    required this.results,
  });

  bool get hasFailures => results.any((r) => !r.isSuccessful);

  Map<String, dynamic> toJson() => {
        'activationTime': activationTime.toIso8601String(),
        'userName': userName,
        'deviceId': deviceId,
        'accountId': accountId,
        'alertStatus': alertStatus,
        'locationUrl': locationUrl,
        'message': message,
        'results': results.map((r) => r.toJson()).toList(),
      };
}

class QueuedEmergencyAlert {
  final EmergencyContact contact;
  final String message;
  final DateTime activationTime;

  const QueuedEmergencyAlert({
    required this.contact,
    required this.message,
    required this.activationTime,
  });

  Map<String, dynamic> toJson() => {
        'contact': contact.toJson(),
        'message': message,
        'activationTime': activationTime.toIso8601String(),
      };

  factory QueuedEmergencyAlert.fromJson(Map<String, dynamic> json) =>
      QueuedEmergencyAlert(
        contact: EmergencyContact.fromJson(json['contact']),
        message: json['message'],
        activationTime: DateTime.parse(json['activationTime']),
      );
}
