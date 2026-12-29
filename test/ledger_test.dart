import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:pisoplan/ledger.dart';

void main() {
  test('centavos are exact and input has bounded precision', () {
    expect(cents('1,275.50'), 127550);
    expect(cents('0.01'), 1);
    expect(cents('999,999,999.99'), maxAmount);
    expect(money(123456789), '₱1,234,567.89');
    for (final s in ['-1', '5,00', '1.005', '1e3', '1000000000']) {
      expect(cents(s), 0);
    }
  });
  final db = Ledger.fresh();
  final planned = db
      .change(
        category: db.cats.first.budget(
          '2025-01',
          500000,
          const Alert(31, '07:45'),
        ),
      )
      .change(
        expense: const Expense(
          'a',
          'c0',
          '2025-02-12',
          127550,
          'Cash',
          'Weekly groceries',
        ),
      )
      .change(
        expense: const Expense('b', 'c3', '2025-02-12', 16000, 'GCash', 'Taxi'),
      );
  test(
    'plans carry forward, removal preserves past months, unplanned spending counts',
    () {
      final next = planned.change(
        category: planned.cats.first.budget('2025-03', 0, null),
      );
      expect(Summary(next, '2024-12').budget, 0);
      final feb = Summary(next, '2025-02');
      expect(feb.budget, 500000);
      expect(feb.spent, 143550);
      expect(feb.unplanned, 16000);
      expect(feb.items.first.note, 'Taxi');
      expect(feb.filter('TAX', 'c3', 'GCash').single.amount, 16000);
      expect(feb.filter('taxi', '', 'Bank'), isEmpty);
      expect(Summary(next, '2025-03').budget, 0);
      expect(next.cats.first.rem, isNull);
      expect(planned.cats.first.rem!.time, '07:45');
    },
  );
  test('monthly preview handles leap day and year boundaries', () {
    expect(
      const Alert(31, '09:00').next(DateTime(2028, 2)),
      DateTime(2028, 2, 29, 9),
    );
    expect(
      const Alert(1, '08:00').next(DateTime(2026, 12, 31)),
      DateTime(2027, 1, 1, 8),
    );
  });
  test('v1 round trip with custom categories and wallet nicknames', () {
    final data = planned.change(
      category: const Category('pets', 'Pets'),
      source: 'BPI',
      expense: const Expense('c', 'pets', '2025-02-01', 24025, 'BPI', '🐾'),
    );
    expect(Ledger.decode(data.encode()).encode(), data.encode());
    expect(() => newName('  pets  ', ['Pets']), throwsFormatException);
  });
  test('reject malformed or inconsistent backups before replacing records', () {
    for (final mutate in <void Function(dynamic)>[
      (d) => d['version'] = 2,
      (d) => d['items'][0]['date'] = '2025-02-29',
      (d) => d['items'][0]['amount'] = 1.2,
      (d) => d['items'][0]['cat'] = 'missing',
      (d) => d['items'][1]['id'] = 'a',
      (d) => d['cats'][0]['rem']['day'] = 32,
      (d) => d['cats'][0]['plans'] = {},
      (d) => d['wallets'] = ['Bank'],
      (d) => d['cats'][0]['plans']['3025-12'] = 100,
    ]) {
      final d = jsonDecode(planned.encode());
      mutate(d);
      expect(() => Ledger.decode(jsonEncode(d)), throwsFormatException);
    }
  });
}
