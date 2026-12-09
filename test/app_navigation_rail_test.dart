import 'package:clock_in_clock_out/widgets/app_navigation_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('six bottom destinations remain usable on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            destinations: const [
              AppNavigationItem(
                label: Text('Employees'),
                icon: Icons.badge_outlined,
                selectedIcon: Icons.badge,
              ),
              AppNavigationItem(
                label: Text('Locations'),
                icon: Icons.store_outlined,
                selectedIcon: Icons.store,
              ),
              AppNavigationItem(
                label: Text('Calendar'),
                icon: Icons.calendar_month_outlined,
                selectedIcon: Icons.calendar_month,
              ),
              AppNavigationItem(
                label: Text('Shifts'),
                icon: Icons.schedule_outlined,
                selectedIcon: Icons.schedule,
              ),
              AppNavigationItem(
                label: Text('Time off'),
                icon: Icons.event_available_outlined,
                selectedIcon: Icons.event_available,
              ),
              AppNavigationItem(
                label: Text('Payroll'),
                icon: Icons.payments_outlined,
                selectedIcon: Icons.payments,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final navigationScroll = find.descendant(
      of: find.byType(AppBottomNavigationBar),
      matching: find.byType(SingleChildScrollView),
    );
    expect(navigationScroll, findsOneWidget);
    expect(find.text('Employees'), findsOneWidget);
    expect(find.text('Payroll'), findsOneWidget);

    await tester.drag(navigationScroll, const Offset(-160, 0));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
