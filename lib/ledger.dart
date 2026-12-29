import 'dart:convert';
import 'dart:math';

const defaults = [
  'Groceries',
  'Bills',
  'Dining',
  'Transport',
  'Shopping',
  'Home',
  'Health',
  'Other',
];
const maxAmount = 99999999999;
const maxBytes = 12000000;
String two(int n) => n.toString().padLeft(2, '0');
String monthOf(DateTime date) => '${date.year}-${two(date.month)}';
String dateOf(DateTime date) => '${monthOf(date)}-${two(date.day)}';
String get currentMonth => monthOf(DateTime.now());
String uid() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    Random.secure().nextInt(1 << 30).toRadixString(36);

int cents(String input) {
  final text = input.trim();
  if (!RegExp(
    r'^(?:\d{1,9}|\d{1,3}(?:,\d{3}){1,2})(?:\.\d{1,2})?$',
  ).hasMatch(text))
    return 0;
  final parts = text.replaceAll(',', '').split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
}

String decimal(int value) =>
    (value ~/ 100).toString() +
    (value % 100 == 0 ? '' : '.' + two(value % 100));
String money(int value) =>
    '₱' +
    decimal(
      value,
    ).replaceAllMapped(RegExp(r'\d(?=(?:\d{3})+(?:\.|$))'), (m) => m[0]! + ',');

String newName(String text, Iterable<String> existing) {
  final name = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (name.isEmpty || name.length > 28)
    throw const FormatException('Enter a name of 1 to 28 characters.');
  if (existing.any((x) => x.toLowerCase() == name.toLowerCase()))
    throw const FormatException('That name already exists.');
  return name;
}

class Alert {
  final int day;
  final String time;
  const Alert(this.day, this.time);
  DateTime next(DateTime now) {
    for (int offset = 0; ; offset++) {
      final month = now.month + offset;
      final last = DateTime(now.year, month + 1, 0).day;
      final at = DateTime(
        now.year,
        month,
        min(day, last),
        int.parse(time.substring(0, 2)),
        int.parse(time.substring(3)),
      );
      if (at.isAfter(now)) return at;
    }
  }

  Map<String, dynamic> toJson() => {'day': day, 'time': time};
}

class Category {
  final String id, name;
  final int style;
  final Map<String, int> plans;
  final Alert? rem;
  const Category(
    this.id,
    this.name, [
    this.style = 8,
    this.plans = const {},
    this.rem,
  ]);
  int plan(String month) {
    var key = '';
    for (final m in plans.keys) {
      if (m.compareTo(month) <= 0 && m.compareTo(key) > 0) key = m;
    }
    return plans[key] ?? 0;
  }

  Category budget(String month, int amount, Alert? reminder) => Category(
    id,
    name,
    style,
    {...plans, month: amount},
    amount > 0 ? reminder : null,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'style': style,
    'plans': plans,
    'rem': rem,
  };
}

class Expense {
  final String id, cat, date, wallet, note;
  final int amount;
  const Expense(
    this.id,
    this.cat,
    this.date,
    this.amount,
    this.wallet,
    this.note,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'cat': cat,
    'date': date,
    'amount': amount,
    'wallet': wallet,
    'note': note,
  };
}

class Ledger {
  final List<Category> cats;
  final List<String> wallets;
  final List<Expense> items;
  Ledger(this.cats, this.wallets, this.items);
  factory Ledger.fresh() => Ledger(
    [
      for (var i = 0; i < defaults.length; i++)
        Category('c' + i.toString(), defaults[i], i),
    ],
    ['Cash', 'GCash', 'Maya', 'Bank', 'Card'],
    [],
  );
  late final byId = {for (final c in cats) c.id: c};
  Ledger change({
    Category? category,
    String? source,
    Expense? expense,
    String? delete,
  }) => Ledger(
    [
      for (final c in cats)
        if (c.id == category?.id) category! else c,
      if (category != null && !byId.containsKey(category.id)) category,
    ],
    [...wallets, if (source != null) source],
    [
      for (final e in items)
        if (e.id != delete)
          if (e.id == expense?.id) expense! else e,
      if (expense != null && !items.any((e) => e.id == expense.id)) expense,
    ],
  );
  String encode() {
    final raw = jsonEncode({
      'version': 1,
      'cats': cats,
      'wallets': wallets,
      'items': items,
    });
    if (utf8.encode(raw).length > maxBytes)
      throw const FormatException('The file exceeds 12 MB.');
    return raw;
  }

  // The original v1 backup and the Android preference use the same schema.
  factory Ledger.decode(String raw, {DateTime? today, bool external = true}) {
    const invalid = FormatException('Choose a valid PisoPlan backup.');
    void require(bool ok) {
      if (!ok) throw invalid;
    }

    final now = today ?? DateTime.now();
    final month = monthOf(now);
    final date = dateOf(now);
    final ids = <String>{}, names = <String>{}, entries = <String>{};
    final idPattern = RegExp(r'^[a-z0-9]{1,32}$');
    final monthPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
    final clock = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    bool name(String s) => s.trim().isNotEmpty && s.length <= 28;
    bool validDate(String s) {
      if (s.length != 10 ||
          s.compareTo('1900-01-01') < 0 ||
          (external && s.compareTo(date) > 0))
        return false;
      final parsed = DateTime.tryParse(s);
      return parsed != null && dateOf(parsed) == s;
    }

    try {
      require(utf8.encode(raw).length <= maxBytes);
      final Map<String, dynamic> data = jsonDecode(raw);
      require(data['version'] == 1);
      final wallets = List<String>.from(data['wallets']);
      require(
        wallets.isNotEmpty &&
            wallets.every(name) &&
            wallets.toSet().length == wallets.length,
      );
      final List<dynamic> categories = data['cats'];
      require(categories.length >= defaults.length);
      final cats = <Category>[];
      for (final Map<String, dynamic> c in categories) {
        final String id = c['id'], title = c['name'];
        final int style = c['style'];
        require(
          idPattern.hasMatch(id) &&
              ids.add(id) &&
              name(title) &&
              names.add(title) &&
              style >= 0 &&
              style <= 8,
        );
        require(
          cats.length >= defaults.length || title == defaults[cats.length],
        );
        final plans = Map<String, int>.from(c['plans']);
        for (final p in plans.entries) {
          require(
            monthPattern.hasMatch(p.key) &&
                (!external || p.key.compareTo(month) <= 0) &&
                p.value >= 0 &&
                p.value <= maxAmount,
          );
        }
        require(c.containsKey('rem'));
        final r = c['rem'];
        final alert = r == null ? null : Alert(r['day'], r['time']);
        final cat = Category(id, title, style, plans, alert);
        if (alert != null)
          require(
            alert.day >= 1 &&
                alert.day <= 31 &&
                clock.hasMatch(alert.time) &&
                (!external || cat.plan(month) > 0),
          );
        cats.add(cat);
      }
      final items = <Expense>[];
      final sources = wallets.toSet();
      final List<dynamic> list = data['items'];
      for (final Map<String, dynamic> i in list) {
        final e = Expense(
          i['id'],
          i['cat'],
          i['date'],
          i['amount'],
          i['wallet'],
          i['note'],
        );
        require(
          idPattern.hasMatch(e.id) &&
              entries.add(e.id) &&
              ids.contains(e.cat) &&
              sources.contains(e.wallet) &&
              e.amount > 0 &&
              e.amount <= maxAmount &&
              e.note.length <= 90 &&
              validDate(e.date),
        );
        items.add(e);
      }
      return Ledger(cats, wallets, items);
    } catch (_) {
      throw invalid;
    }
  }
}

class Summary {
  final Ledger ledger;
  final String month;
  final used = <String, int>{};
  final items = <Expense>[];
  int budget = 0, spent = 0, unplanned = 0;
  Summary(this.ledger, this.month) {
    final days = <String, List<Expense>>{};
    for (final e in ledger.items.reversed) {
      if (!e.date.startsWith(month)) continue;
      (days[e.date] ??= []).add(e);
      spent += e.amount;
      used[e.cat] = (used[e.cat] ?? 0) + e.amount;
    }
    for (final day in (days.keys.toList()..sort()).reversed) {
      items.addAll(days[day]!);
    }
    for (final c in ledger.cats) {
      final amount = c.plan(month);
      budget += amount;
      if (amount == 0) unplanned += used[c.id] ?? 0;
    }
  }
  List<Expense> filter(String query, String cat, String source) {
    final term = query.trim().toLowerCase();
    return items
        .where(
          (e) =>
              (cat.isEmpty || e.cat == cat) &&
              (source.isEmpty || source == e.wallet) &&
              [
                ledger.byId[e.cat]!.name,
                e.note,
                e.wallet,
              ].join(' ').toLowerCase().contains(term),
        )
        .toList();
  }
}
