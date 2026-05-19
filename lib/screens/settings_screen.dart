import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_state.dart';
import '../constants.dart';
import '../services/alert_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const double _minSensitivity = 10;
  static const double _maxSensitivity = 35;
  static const double _defaultSensitivity = _minSensitivity;

  final _appState = AppState();
  final _alertService = AlertService();
  final _nameController = TextEditingController();
  final _accountController = TextEditingController();
  double _sensitivity = _defaultSensitivity; // g-force threshold

  @override
  void initState() {
    super.initState();
    _loadSensitivity();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  Future<void> _loadSensitivity() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSensitivity = prefs.getDouble('sensitivity') ?? kCrashThreshold;
    final clampedSensitivity = _clampSensitivity(savedSensitivity);
    if (savedSensitivity != clampedSensitivity) {
      await prefs.setDouble('sensitivity', clampedSensitivity);
    }
    if (!mounted) return;
    setState(() {
      _sensitivity = clampedSensitivity;
    });
  }

  Future<void> _saveSensitivity(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('sensitivity', _clampSensitivity(value));
  }

  Future<void> _loadProfile() async {
    final name = await _alertService.getUserFullName();
    final accountId = await _alertService.getAccountId();
    if (!mounted) return;
    setState(() {
      _nameController.text = name;
      _accountController.text = accountId;
    });
  }

  Future<void> _saveAllSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('crashDetection', _appState.crashDetectionEnabled);
    await prefs.setBool('notifyHospital', _appState.notifyHospital);
    await prefs.setBool('notifyPolice', _appState.notifyPolice);
    await prefs.setBool('notifyContacts', _appState.notifyContacts);
    await prefs.setBool('shareGPS', _appState.shareGPS);
    _appState.updateSettings(delay: 10);
    await prefs.setInt('alertDelay', 10);
    await prefs.setString('riderMode', _appState.riderMode);
    await _saveSensitivity(_sensitivity);
    await _alertService.saveRiderProfile(
      fullName: _nameController.text,
      accountId: _accountController.text,
    );
  }

  String _sensitivityLabel(double val) {
    if (val <= 15) return 'Very High';
    if (val <= 20) return 'High';
    if (val <= 25) return 'Medium';
    return 'Low';
  }

  double _clampSensitivity(double value) =>
      value.clamp(_minSensitivity, _maxSensitivity).toDouble();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              color: kRed, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.settings, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          const Text('Settings',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [

          // ─── Detection ──────────────────────────────────────────────────
          const SectionLabel('Detection'),
          AppCard(child: Column(children: [
            _ToggleRow(
              icon: Icons.car_crash_outlined,
              iconBg: kRedLight, iconFg: kRed,
              label: 'Crash Detection',
              value: _appState.crashDetectionEnabled,
              onChanged: (v) => setState(() =>
                _appState.updateSettings(crashDetection: v)),
            ),
            _ValueRow(
              icon: Icons.timer_outlined,
              iconBg: kAmberLight, iconFg: kAmber,
              label: 'Alert Delay',
              value: '10 seconds',
            ),
            // Sensitivity slider
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        color: kBlueLight,
                        borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.sensors, color: kBlue, size: 16),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('Impact Sensitivity',
                      style: TextStyle(fontSize: 14))),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: kBlueLight,
                        borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        '${_sensitivityLabel(_sensitivity)} (${_sensitivity.toStringAsFixed(0)}g)',
                        style: const TextStyle(
                          fontSize: 11, color: kBlue,
                          fontWeight: FontWeight.w500)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Text('High', style: TextStyle(fontSize: 11, color: kGray)),
                    Expanded(
                      child: Slider(
                        value: _sensitivity,
                        min: _minSensitivity,
                        max: _maxSensitivity,
                        divisions: 5,
                        activeColor: kBlue,
                        inactiveColor: kBlueLight,
                        onChanged: (v) => setState(() => _sensitivity = v),
                      ),
                    ),
                    const Text('Low', style: TextStyle(fontSize: 11, color: kGray)),
                  ]),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Lower = triggers on smaller impacts. '
                      'Higher = only triggers on severe crashes.',
                      style: TextStyle(fontSize: 11, color: kGray),
                    ),
                  ),
                ],
              ),
            ),
          ])),
          const SizedBox(height: 14),

          // ─── Alerts ─────────────────────────────────────────────────────
          const SectionLabel('Alerts'),
          AppCard(child: Column(children: [
            _ToggleRow(
              icon: Icons.local_hospital_outlined,
              iconBg: kRedLight, iconFg: kRed,
              label: 'Notify Hospital',
              value: _appState.notifyHospital,
              onChanged: (v) => setState(() =>
                _appState.updateSettings(hospital: v)),
            ),
            _ToggleRow(
              icon: Icons.security_outlined,
              iconBg: kBlueLight, iconFg: kBlue,
              label: 'Notify Police',
              value: _appState.notifyPolice,
              onChanged: (v) => setState(() =>
                _appState.updateSettings(police: v)),
            ),
            _ToggleRow(
              icon: Icons.people_outline,
              iconBg: kGreenLight, iconFg: kGreen,
              label: 'Notify Contacts',
              value: _appState.notifyContacts,
              onChanged: (v) => setState(() =>
                _appState.updateSettings(contacts: v)),
            ),
            _ToggleRow(
              icon: Icons.location_on_outlined,
              iconBg: kAmberLight, iconFg: kAmber,
              label: 'Share GPS Location',
              value: _appState.shareGPS,
              isLast: true,
              onChanged: (v) => setState(() =>
                _appState.updateSettings(gps: v)),
            ),
          ])),
          const SizedBox(height: 14),

          // ─── Rider Type ─────────────────────────────────────────────────
          const SectionLabel('Emergency Profile'),
          AppCard(child: Column(children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _accountController,
              decoration: const InputDecoration(
                labelText: 'Registered account ID',
                border: OutlineInputBorder(),
              ),
            ),
          ])),
          const SizedBox(height: 14),

          const SectionLabel('Rider Type'),
          AppCard(child: Column(children: [
            _ValueRow(
              icon: Icons.two_wheeler,
              iconBg: const Color(0xFFF1EFE8),
              iconFg: kGray,
              label: 'Rider Mode',
              value: _appState.riderMode,
              isLast: true,
              onTap: _showRiderModePicker,
            ),
          ])),
          const SizedBox(height: 14),

          // ─── About ──────────────────────────────────────────────────────
          const SectionLabel('About'),
          const AppCard(child: Column(children: [
            _ValueRow(
              icon: Icons.info_outline,
              iconBg: kBlueLight, iconFg: kBlue,
              label: 'Version',
              value: '1.0.0',
            ),
            _ValueRow(
              icon: Icons.devices_outlined,
              iconBg: kGreenLight, iconFg: kGreen,
              label: 'Hardware',
              value: 'ESP32-S3 + MPU6050',
              isLast: true,
            ),
          ])),
          const SizedBox(height: 14),

          // Save button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                await _saveAllSettings();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✓ Settings saved'),
                      backgroundColor: kGreen,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: kRedLight,
                foregroundColor: kRedDark,
                side: const BorderSide(color: kRed, width: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save Settings',
                style: TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _showRiderModePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Rider Mode',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
          ...['Motorcycle', 'Bicycle', 'E-Scooter'].map((mode) => ListTile(
            leading: Icon(mode == 'Motorcycle'
              ? Icons.two_wheeler
              : mode == 'Bicycle'
                ? Icons.directions_bike
                : Icons.electric_scooter),
            title: Text(mode),
            trailing: _appState.riderMode == mode
              ? const Icon(Icons.check, color: kGreen) : null,
            onTap: () {
              setState(() => _appState.updateSettings(mode: mode));
              Navigator.pop(context);
            },
          )),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg, iconFg;
  final String label;
  final bool value, isLast;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.icon, required this.iconBg, required this.iconFg,
    required this.label, required this.value, required this.onChanged,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      border: isLast ? null : const Border(
        bottom: BorderSide(color: Color(0xFFEEEEEE)))),
    child: Row(children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(color: iconBg,
          borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: iconFg, size: 16),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(label,
        style: const TextStyle(fontSize: 14))),
      Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: kGreen,
        activeTrackColor: kGreenLight,
      ),
    ]),
  );
}

class _ValueRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg, iconFg;
  final String label, value;
  final bool isLast;
  final VoidCallback? onTap;

  const _ValueRow({
    required this.icon, required this.iconBg, required this.iconFg,
    required this.label, required this.value,
    this.isLast = false, this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(
          bottom: BorderSide(color: Color(0xFFEEEEEE)))),
      child: Row(children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: iconBg,
            borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: iconFg, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        Text(value, style: const TextStyle(fontSize: 13, color: kGray)),
        if (onTap != null) ...[
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 16, color: kGray),
        ],
      ]),
    ),
  );
}
