import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pisoplan/ledger.dart';
import 'package:pisoplan/local.dart';
import 'package:pisoplan/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? legacy, stored, backup;
  bool reject = false, launch = false;
  int writes = 0;
  setUp(() {
    legacy = stored = backup = null;
    reject = launch = false;
    writes = 0;
    messenger.setMockMethodCallHandler(Local.channel, (call) async {
      switch (call.method) {
        case 'legacy':
          return legacy;
        case 'load':
          return stored;
        case 'store':
        case 'restore':
          if (reject) throw PlatformException(code: 'full');
          writes++;
          stored = call.arguments as String;
          return true;
        case 'openBudgets':
          return launch;
        case 'import':
          return backup;
        case 'export':
          backup = call.arguments as String;
          return true;
        default:
          return true;
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(Local.channel, null));
  test(
    'migration retries after a failed write and never overwrites SQLite',
    () async {
      legacy = Ledger.fresh().change(source: 'BDO').encode();
      final local = Local();
      reject = true;
      await expectLater(local.load(), throwsA(isA<PlatformException>()));
      expect(stored, isNull);
      reject = false;
      expect((await local.load()).wallets.last, 'BDO');
      legacy = Ledger.fresh().encode();
      expect((await local.load()).wallets.last, 'BDO');
      expect(writes, 1);
    },
  );
  test('corrupt local data cannot trigger a reset or stale import', () async {
    stored = 'invalid';
    legacy = Ledger.fresh().encode();
    await expectLater(Local().load(), throwsFormatException);
    expect(writes, 0);
  });

  Future<void> open(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 710);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const PisoPlan());
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Future<void> click(WidgetTester t, String label) =>
      tap(t, find.text(label).last);
  testWidgets(
    'budget, reminder, expense, history, edit and delete on a narrow phone',
    (t) async {
      await open(t);
      await click(t, 'Groceries');
      await t.enterText(find.byType(TextField).first, '5,000.00');
      await click(t, 'Monthly reminder');
      await click(t, 'Save budget');
      expect(Ledger.decode(stored!).cats.first.rem!.day, 1);
      await tap(t, find.byType(FloatingActionButton));
      await click(t, 'Choose a category');
      await click(t, 'Groceries');
      await t.enterText(find.byType(TextField).first, '1275.50');
      await t.enterText(find.byType(TextField).last, 'Weekly groceries');
      await click(t, 'Save expense');
      expect(find.text('₱3,724.50'), findsOneWidget);
      await click(t, 'History');
      await t.enterText(find.byType(TextField).first, 'weekly');
      await t.pumpAndSettle();
      await click(t, 'Weekly groceries');
      await t.enterText(find.byType(TextField).first, '5100.05');
      await click(t, 'Save changes');
      expect(Ledger.decode(stored!).items.single.amount, 510005);
      await click(t, 'Weekly groceries');
      await click(t, 'Delete expense');
      await click(t, 'Delete');
      expect(Ledger.decode(stored!).items, isEmpty);
      await click(t, 'Home');
      await tap(t, find.byTooltip('Previous month'));
      expect(find.text('Return to this month'), findsOneWidget);
    },
  );
  testWidgets('a notification opens budgets and restore needs confirmation', (
    t,
  ) async {
    launch = true;
    legacy = Ledger.fresh().change(source: 'BPI').encode();
    await open(t);
    expect(find.text('Monthly allocation'), findsOneWidget);
    await click(t, 'More');
    await click(t, 'Save a backup');
    expect(backup, legacy);
    backup = 'invalid';
    await click(t, 'Restore a backup');
    expect(writes, 1);
    backup = Ledger.fresh().encode();
    await click(t, 'Restore a backup');
    await click(t, 'Cancel');
    expect(writes, 1);
    await click(t, 'Restore a backup');
    await click(t, 'Restore and replace');
    expect(writes, 2);
    expect(stored, backup);
  });
}
