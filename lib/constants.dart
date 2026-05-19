import 'package:flutter/material.dart';

// ─── COLORS ──────────────────────────────────────────────────────────────────
const kRed       = Color(0xFFE24B4A);
const kRedLight  = Color(0xFFFCEBEB);
const kRedDark   = Color(0xFF791F1F);
const kGreen     = Color(0xFF639922);
const kGreenLight= Color(0xFFEAF3DE);
const kGreenDark = Color(0xFF27500A);
const kAmber     = Color(0xFFBA7517);
const kAmberLight= Color(0xFFFAEEDA);
const kBlue      = Color(0xFF185FA5);
const kBlueLight = Color(0xFFE6F1FB);
const kGray      = Color(0xFF5F5E5A);
const kGrayLight = Color(0xFFF1EFE8);
const kBg        = Color(0xFFF5F5F5);

// ─── BLUETOOTH DEVICE NAME ───────────────────────────────────────────────────
const kHelmetName = 'CrashHelmet';
const kCrashSignal   = 'CRASH';
const kCrashThreshold = 2.5; // g-force — adjust in firmware too

// ─── SHARED WIDGETS ───────────────────────────────────────────────────────────
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  const AppCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) => Container(
    padding: padding ?? const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.black12, width: 0.5),
    ),
    child: child,
  );
}

class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11, fontWeight: FontWeight.w500,
        color: kGray, letterSpacing: 0.5,
      )),
  );
}

class StatusBadge extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const StatusBadge(this.text, {super.key, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Text(text, style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w500)),
  );
}

class SensorChip extends StatelessWidget {
  final String value, label;
  final Color? valueColor;
  const SensorChip({super.key, required this.value, required this.label, this.valueColor});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(8)),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500,
          color: valueColor ?? Colors.black87)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 10, color: kGray)),
      ]),
    ),
  );
}

class DividerRow extends StatelessWidget {
  final String label;
  final Widget trailing;
  final bool isLast;
  const DividerRow({super.key, required this.label, required this.trailing, this.isLast = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      border: isLast ? null : const Border(
        bottom: BorderSide(color: Color(0xFFEEEEEE)))),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: kGray))),
      trailing,
    ]),
  );
}
