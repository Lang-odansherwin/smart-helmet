import 'package:flutter_test/flutter_test.dart';
import 'package:smart_helmet/main.dart';

void main() {
  testWidgets('Splash screen shows app title and Get Started button',
    (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHelmetApp());
    expect(find.text('SmartHelmet\nSafety System'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Get Started navigates to Dashboard',
    (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHelmetApp());
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('Dashboard shows system status section',
    (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHelmetApp());
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('SYSTEM STATUS'), findsOneWidget);
  });
}
