import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/quick_actions/presentation/quick_actions_screen.dart';

void main() {
  testWidgets(
      'QuickActionsScreen displays all 9 grouped shortcuts and handles offline scheduling guard',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOfflineProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const QuickActionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What can we help you with?'), findsOneWidget);
    expect(find.text('Healthcare Services'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('My Health'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('My Health'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Discovery & Support'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Discovery & Support'), findsOneWidget);

    for (final item in QuickActionsScreen.allShortcuts.reversed) {
      await tester.scrollUntilVisible(
        find.byKey(Key('quickAction_${item.id}')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(Key('quickAction_${item.id}')),
        findsOneWidget,
      );
    }

    await tester.ensureVisible(
      find.byKey(const Key('quickAction_book_appointment')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quickAction_book_appointment')));
    await tester.pumpAndSettle();
    expect(find.text("You're offline"), findsOneWidget);
  });
}
