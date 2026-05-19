import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants.dart';
import '../services/alert_service.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _alertService = AlertService();
  List<EmergencyContact> _contacts = [];

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    await _alertService.loadContacts();
    if (mounted) {
      setState(() {
        _contacts = _alertService.contacts;
      });
    }
  }

  Future<void> _call(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _showContactForm([EmergencyContact? existing]) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    String contactType = existing?.type ?? 'personal';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 16,
                left: 16,
                right: 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existing == null ? 'Add Contact' : 'Edit Contact',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Hospital'),
                        value: 'hospital',
                        groupValue: contactType,
                        onChanged: (value) {
                          if (value != null) setModalState(() => contactType = value);
                        },
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Police'),
                        value: 'police',
                        groupValue: contactType,
                        onChanged: (value) {
                          if (value != null) setModalState(() => contactType = value);
                        },
                      ),
                    ),
                  ]),
                  Row(children: [
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Personal'),
                        value: 'personal',
                        groupValue: contactType,
                        onChanged: (value) {
                          if (value != null) setModalState(() => contactType = value);
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final name = nameController.text.trim();
                        final phone = phoneController.text.trim();
                        if (name.isEmpty || phone.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please enter both name and phone.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }
                        final contact = EmergencyContact(
                          name: name,
                          phone: phone,
                          type: contactType,
                        );
                        if (existing == null) {
                          await _alertService.addContact(contact);
                        } else {
                          await _alertService.updateContact(existing, contact);
                        }
                        if (context.mounted) Navigator.pop(context);
                        await _loadContacts();
                      },
                      child: Text(existing == null ? 'Add Contact' : 'Save Changes'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _removeContact(EmergencyContact contact) async {
    await _alertService.removeContact(contact);
    await _loadContacts();
  }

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
            child: const Icon(Icons.people, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          const Text('Emergency Contacts',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: kGreenLight, borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.add, color: kGreen, size: 18),
              ),
              onPressed: () => _showContactForm(),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const SectionLabel('Emergency Contacts'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(children: [
              for (final contact in _contacts.where((c) => c.type != 'personal'))
                _ContactItem(
                  initials: contact.type == 'hospital' ? '🏥' : '🛡️',
                  name: contact.name,
                  role: '${contact.type == 'police' ? 'Emergency' : 'Service'} · ${contact.phone}',
                  avatarBg: contact.type == 'hospital' ? kRedLight : kBlueLight,
                  isEmoji: true,
                  onCall: () => _call(contact.phone),
                  onEdit: () => _showContactForm(contact),
                  onDelete: () => _removeContact(contact),
                  isLast: _contacts.where((c) => c.type != 'personal').last == contact,
                ),
              if (_contacts.where((c) => c.type != 'personal').isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No emergency services saved yet.',
                    style: TextStyle(color: kGray, fontSize: 13)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          const SectionLabel('Personal Contacts'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(children: [
              for (final contact in _contacts.where((c) => c.type == 'personal'))
                _ContactItem(
                  initials: contact.name.split(' ').map((p) => p.isNotEmpty ? p[0] : '').join().toUpperCase().substring(0, min(2, contact.name.length)),
                  name: contact.name,
                  role: 'Personal · ${contact.phone}',
                  avatarBg: kGreenLight,
                  avatarFg: kGreenDark,
                  onCall: () => _call(contact.phone),
                  onEdit: () => _showContactForm(contact),
                  onDelete: () => _removeContact(contact),
                  isLast: _contacts.where((c) => c.type == 'personal').last == contact,
                ),
              if (_contacts.where((c) => c.type == 'personal').isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Add your number to receive demo crash alerts.',
                    style: TextStyle(color: kGray, fontSize: 13)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.send),
              label: const Text('Send Test Alert to All Contacts'),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Send Test Alert'),
                  content: const Text(
                    'This will send an SMS to all emergency contacts '
                    'with your current GPS location. Continue?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _alertService.sendEmergencyAlerts();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Test alert sent!'),
                              backgroundColor: kGreen,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      child: const Text('Send'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ContactItem extends StatelessWidget {
  final String initials, name, role;
  final Color avatarBg;
  final Color? avatarFg;
  final bool isEmoji, isLast;
  final VoidCallback? onCall, onEdit, onDelete;

  const _ContactItem({
    required this.initials,
    required this.name,
    required this.role,
    required this.avatarBg,
    this.avatarFg,
    this.isEmoji = false,
    this.isLast = false,
    this.onCall,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(
          bottom: BorderSide(color: Color(0xFFEEEEEE)))),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: avatarBg,
          child: Text(
            initials,
            style: TextStyle(
              fontSize: isEmoji ? 18 : 14,
              fontWeight: FontWeight.w500,
              color: avatarFg ?? Colors.black87,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(
              fontWeight: FontWeight.w500, fontSize: 14)),
            Text(role, style: const TextStyle(color: kGray, fontSize: 12)),
          ],
        )),
        if (onCall != null)
          _ActionBtn(icon: Icons.phone_outlined, onTap: onCall!, bg: kGreenLight),
        if (onEdit != null) ...[
          const SizedBox(width: 6),
          _ActionBtn(icon: Icons.edit_outlined, onTap: onEdit!, bg: const Color(0xFFF1EFE8)),
        ],
        if (onDelete != null) ...[
          const SizedBox(width: 6),
          _ActionBtn(icon: Icons.delete_outline, onTap: onDelete!, bg: const Color(0xFFFCEBEB)),
        ],
      ]),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color bg;
  const _ActionBtn({required this.icon, required this.onTap, required this.bg});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 32, height: 32,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12, width: 0.5)),
      child: Icon(icon, size: 16, color: kGray),
    ),
  );
}