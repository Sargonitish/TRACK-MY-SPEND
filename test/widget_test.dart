import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/main.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('Home loads default categories and adds a cash expense',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final db = DatabaseService(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
    );
    final store = SpendStore(db: db);
    await tester.runAsync(() => store.initialize());

    await tester.pumpWidget(SpendTrackApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('SpendTrack'), findsOneWidget);
    expect(find.text('Spent today'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Scan & Pay'), findsOneWidget);

    // Tap Food category -> opens AddExpenseScreen
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();

    expect(find.text('Add expense'), findsOneWidget);

    // Enter 150 on keypad and save as cash
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pump();

    expect(find.text('₹150'), findsOneWidget);

    await tester.tap(find.text('Save as cash'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Back on Home with ₹150 reflected
    expect(find.text('₹150'), findsAtLeastNWidgets(1));

    await tester.runAsync(() => db.close());
  });
}
