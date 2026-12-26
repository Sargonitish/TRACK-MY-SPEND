import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/main.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('History filters, edits, and deletes with undo',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final db = DatabaseService(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
    );
    final store = SpendStore(db: db);
    await tester.runAsync(() async {
      await store.initialize();
      await store.addCashExpense(
        amountPaise: 12000,
        categoryId: 'food',
        note: 'Masala dosa',
      );
      await store.addCashExpense(
        amountPaise: 50000,
        categoryId: 'travel',
        note: 'Metro card',
      );
    });

    await tester.pumpWidget(SpendTrackApp(store: store));
    await tester.pumpAndSettle();

    // Navigate to History tab
    await tester.tap(find.text('History'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masala dosa'), findsOneWidget);
    expect(find.text('Metro card'), findsOneWidget);

    // Search for "dosa"
    await tester.enterText(find.byType(TextField), 'dosa');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masala dosa'), findsOneWidget);
    expect(find.text('Metro card'), findsNothing);

    // Tap Masala dosa to open Edit screen and delete it
    await tester.tap(find.text('Masala dosa'));
    await tester.pumpAndSettle();

    expect(find.text('Edit expense'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete expense'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masala dosa'), findsNothing);
    expect(find.text('Undo'), findsOneWidget);

    // Tap Undo to restore it
    await tester.tap(find.text('Undo'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masala dosa'), findsOneWidget);

    await tester.runAsync(() => db.close());
  });
}
