import 'dart:math';
import 'package:flutter/material.dart';
import 'ledger.dart';
import 'editor.dart';

const brand = Color(0xff5144d7);
const colors = [
  Color(0xff078660),
  Color(0xffb46c08),
  Color(0xffcc4758),
  Color(0xff3970d1),
  Color(0xff994cdc),
  Color(0xff008497),
  Color(0xffc83981),
  Color(0xff64718a),
  brand,
];
const glyphs = [
  Icons.shopping_cart_outlined,
  Icons.bolt,
  Icons.restaurant,
  Icons.directions_car_outlined,
  Icons.shopping_bag_outlined,
  Icons.home_outlined,
  Icons.favorite_outline,
  Icons.more_horiz,
  Icons.sell_outlined,
];

Widget symbol(Category c) => CircleAvatar(
  radius: 19,
  backgroundColor: colors[c.style].withValues(alpha: .1),
  child: Icon(glyphs[c.style], size: 21, color: colors[c.style]),
);
Widget fit(String value, {TextStyle? style}) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: Alignment.centerLeft,
  child: Text(value, style: style),
);
Widget heading(String title, [Widget? action]) => Padding(
  padding: const EdgeInsets.only(top: 18, bottom: 10),
  child: Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      if (action != null) action,
    ],
  ),
);
Widget panel(List<Widget> children) => Material(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  clipBehavior: Clip.antiAlias,
  child: Column(
    children: [
      for (final (i, w) in children.indexed) ...[
        if (i > 0)
          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: Color(0xffeff0f6),
          ),
        w,
      ],
    ],
  ),
);

class Balance extends StatelessWidget {
  final Summary summary;
  final VoidCallback start;
  const Balance(this.summary, this.start, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = summary;
    final left = s.budget - s.spent;
    final ratio = s.budget == 0 ? 0.0 : s.spent / s.budget;
    final accent = left < 0 ? const Color(0xffffd5ad) : const Color(0xffa4f7d7);
    Widget stat(String label, int amount, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 3),
          fit(
            money(amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 19,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff4939c2), Color(0xff6956e9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total spent'),
                      const SizedBox(height: 4),
                      fit(
                        money(s.spent),
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (s.budget > 0)
                  SizedBox.square(
                    dimension: 74,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CircularProgressIndicator(
                            value: min(1.0, ratio),
                            backgroundColor: Colors.white24,
                            color: accent,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: fit(
                            (ratio >= 10
                                    ? '999+'
                                    : (ratio * 100).round().toString()) +
                                '%',
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 60,
                    color: Colors.white70,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            if (s.budget > 0) ...[
              const Divider(color: Colors.white24, height: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  stat('Monthly budget', s.budget, Colors.white),
                  const SizedBox(width: 10),
                  stat(
                    left < 0 ? 'Over budget' : 'Remaining',
                    left.abs(),
                    accent,
                  ),
                ],
              ),
            ] else
              FilledButton.tonal(
                onPressed: start,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: brand,
                ),
                child: Text(
                  s.month == currentMonth
                      ? 'Set a monthly budget'
                      : 'Return to this month',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class BudgetRow extends StatelessWidget {
  final Category category;
  final Summary summary;
  final VoidCallback onTap;
  const BudgetRow(this.category, this.summary, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = category;
    final used = summary.used[c.id] ?? 0, amount = c.plan(summary.month);
    final left = amount - used, current = summary.month == currentMonth;
    final tint = left < 0 ? const Color(0xffb42338) : colors[c.style];
    if (amount == 0)
      return ListTile(
        leading: symbol(c),
        title: Text(c.name),
        subtitle: Text(money(used) + ' spent'),
        trailing: Icon(current ? Icons.add : Icons.chevron_right),
        onTap: onTap,
      );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            symbol(c),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (c.rem != null && current)
                        const Icon(Icons.notifications_outlined, size: 17),
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: fit(
                            money(used),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(
                      value: min(1.0, used / amount),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                      color: tint,
                      backgroundColor: const Color(0xffeef0f5),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: fit(
                          'Budget ' + money(amount),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: fit(
                            money(left.abs()) + (left < 0 ? ' over' : ' left'),
                            style: TextStyle(
                              fontSize: 12,
                              color: tint,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransactionRow extends StatelessWidget {
  final Ledger ledger;
  final Expense expense;
  final VoidCallback onTap;
  const TransactionRow(this.ledger, this.expense, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    final e = expense, c = ledger.byId[e.cat]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            symbol(c),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.note.isEmpty ? c.name : e.note,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      if (e.note.isNotEmpty) c.name,
                      e.wallet,
                      MaterialLocalizations.of(
                        context,
                      ).formatShortMonthDay(DateTime.parse(e.date)),
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: fit(
                  '−' + money(e.amount),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class History extends StatefulWidget {
  final Summary summary;
  final String initialCategory;
  final ValueChanged<Expense> edit;
  final void Function(String, String) filter;
  const History(
    this.summary,
    this.initialCategory,
    this.edit,
    this.filter, {
    super.key,
  });
  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  final search = TextEditingController();
  late String cat = widget.initialCategory;
  String source = '';
  int limit = 60;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void change(String c, String s) {
    setState(() {
      cat = c;
      source = s;
      limit = 60;
    });
    widget.filter(cat, source);
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.summary.ledger;
    final rows = widget.summary.filter(search.text, cat, source);
    final sum = rows.fold(0, (total, e) => total + e.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: search,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search expenses',
          ),
          onChanged: (_) => setState(() => limit = 60),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: dropdown('Category', cat, {
                '': 'All categories',
                for (final c in db.cats) c.id: c.name,
              }, (v) => change(v, source)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: dropdown('Paid from', source, {
                '': 'All sources',
                for (final w in db.wallets) w: w,
              }, (v) => change(cat, v)),
            ),
          ],
        ),
        heading(
          rows.length.toString() +
              (rows.length == 1 ? ' expense' : ' expenses'),
          Flexible(
            child: fit(
              money(sum),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (rows.isEmpty)
          const Text('No matching expenses. Try another month or filter.')
        else
          panel([
            for (final e in rows.take(limit))
              TransactionRow(db, e, () => widget.edit(e)),
          ]),
        if (rows.length > limit)
          TextButton(
            onPressed: () => setState(() => limit += 60),
            child: const Text('Show more'),
          ),
        if (search.text.isNotEmpty || cat.isNotEmpty || source.isNotEmpty)
          TextButton(
            onPressed: () {
              search.clear();
              change('', '');
            },
            child: const Text('Clear filters'),
          ),
      ],
    );
  }
}
