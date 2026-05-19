import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app_state.dart';
import '../constants.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _appState = AppState();

  @override
  void initState() {
    super.initState();
    _appState.addListener(_rebuild);
  }

  @override
  void dispose() {
    _appState.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  String _formatTime(DateTime t) {
    final now = DateTime.now();
    final diff = now.difference(t);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return DateFormat('h:mm a').format(t);
    if (diff.inDays == 1) return 'Yesterday\n${DateFormat('h:mm a').format(t)}';
    return '${DateFormat('MMM d').format(t)}\n${DateFormat('h:mm a').format(t)}';
  }

  @override
  Widget build(BuildContext context) {
    final history = _appState.history;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              color: kRed, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.history, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          const Text('Alert History',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
        ]),
        actions: [
          if (history.isNotEmpty)
            TextButton(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Clear History'),
                  content: const Text('Are you sure you want to delete all alert history?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () {
  Navigator.pop(context);
  _appState.clearHistory();
},
                      child: const Text('Clear',
                        style: TextStyle(color: kRed)),
                    ),
                  ],
                ),
              ),
              child: const Text('Clear', style: TextStyle(color: kGray)),
            ),
        ],
      ),
      body: history.isEmpty
        ? const Center(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.history_outlined,
                size: 52, color: Colors.grey),
              SizedBox(height: 12),
              Text('No alerts yet',
                style: TextStyle(color: kGray, fontSize: 15)),
              Text('Crash events will appear here',
                style: TextStyle(color: kGray, fontSize: 13)),
            ],
          ))
        : ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const SectionLabel('Recent'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: history.asMap().entries.map((entry) {
                    final i = entry.key;
                    final r = entry.value;
                    final isCrash = r.type == 'crash';
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: i < history.length - 1
                          ? const Border(bottom: BorderSide(
                              color: Color(0xFFEEEEEE)))
                          : null,
                      ),
                      child: Row(children: [
                        Container(
                          width: 38, height: 38,
                          decoration: BoxDecoration(
                            color: isCrash ? kRedLight : kAmberLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isCrash
                              ? Icons.car_crash_outlined
                              : Icons.science_outlined,
                            color: isCrash ? kRed : kAmber,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500, fontSize: 13)),
                            Text(r.subtitle,
                              style: const TextStyle(
                                color: kGray, fontSize: 12)),
                          ],
                        )),
                        Text(
                          _formatTime(r.time),
                          style: const TextStyle(fontSize: 11, color: kGray),
                          textAlign: TextAlign.right,
                        ),
                      ]),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
    );
  }
}
