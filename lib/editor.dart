import 'package:flutter/material.dart';
import 'ledger.dart';

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

String nextLabel(BuildContext context, Alert alert) {
  final next = alert.next(DateTime.now());
  return 'Next · ' +
      MaterialLocalizations.of(context).formatMediumDate(next) +
      ' · ' +
      TimeOfDay.fromDateTime(next).format(context);
}

Widget dropdown(
  String label,
  String value,
  Map<String, String> options,
  ValueChanged<String> change,
) => DropdownButtonFormField<String>(
  key: ValueKey((label, value)),
  initialValue: value,
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: [
    for (final o in options.entries)
      DropdownMenuItem(
        value: o.key,
        child: Text(o.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: (v) {
    if (v != null) change(v);
  },
);

enum Edit { expense, budget, category, source }

class Editor extends StatefulWidget {
  final Ledger ledger;
  final Edit mode;
  final Expense? entry;
  final String month, category, wallet;
  final Future<void> Function(Ledger) save;
  const Editor({
    super.key,
    required this.ledger,
    required this.mode,
    required this.month,
    required this.save,
    this.entry,
    this.category = '',
    this.wallet = '',
  });
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  Ledger get db => widget.ledger;
  bool get expense => widget.mode == Edit.expense;
  bool get budget => widget.mode == Edit.budget;
  late String cat = widget.entry?.cat ?? widget.category;
  late String source =
      widget.entry?.wallet ??
      (widget.wallet.isEmpty ? db.wallets.first : widget.wallet);
  late String date =
      widget.entry?.date ??
      (widget.month == currentMonth
          ? dateOf(DateTime.now())
          : widget.month + '-01');
  final amount = TextEditingController(),
      name = TextEditingController(),
      wallet = TextEditingController(),
      note = TextEditingController();
  bool reminder = false, saving = false;
  Alert schedule = const Alert(1, '09:00');
  String? error;
  Category? get selected => db.byId[cat];

  @override
  void initState() {
    super.initState();
    if (budget) {
      loadBudget();
    }
    if (widget.entry != null) {
      amount.text = decimal(widget.entry!.amount);
      note.text = widget.entry!.note;
    }
  }

  void loadBudget() {
    final value = selected?.plan(widget.month) ?? 0;
    amount.text = value == 0 ? '' : decimal(value);
    reminder = selected?.rem != null;
    schedule = selected?.rem ?? const Alert(1, '09:00');
  }

  @override
  void dispose() {
    for (final c in [amount, name, wallet, note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> chooseDate() async {
    final now = DateTime.now(), initial = DateTime.parse(date);
    final pick = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (mounted && pick != null) setState(() => date = dateOf(pick));
  }

  Future<void> chooseTime() async {
    final pick = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(schedule.next(DateTime.now())),
    );
    if (mounted && pick != null)
      setState(
        () => schedule = Alert(
          schedule.day,
          two(pick.hour) + ':' + two(pick.minute),
        ),
      );
  }

  Ledger draft(bool remove) {
    if (budget && widget.month != currentMonth)
      throw const FormatException(
        'The month changed. Reopen Budgets to edit this month.',
      );
    if (remove) {
      return expense
          ? db.change(delete: widget.entry!.id)
          : db.change(category: selected!.budget(widget.month, 0, null));
    }
    if (widget.mode == Edit.source)
      return db.change(source: newName(wallet.text, db.wallets));
    final value = cents(amount.text);
    if ((expense || budget) && value == 0)
      throw const FormatException('Enter ₱0.01 to ₱999,999,999.99.');
    if (cat.isEmpty && (expense || budget))
      throw const FormatException('Choose a category.');
    final c =
        selected ??
        Category(uid(), newName(name.text, db.cats.map((c) => c.name)));
    if (budget)
      return db.change(
        category: c.budget(widget.month, value, reminder ? schedule : null),
      );
    if (!expense) return db.change(category: c);
    if (date.compareTo(dateOf(DateTime.now())) > 0)
      throw const FormatException('Choose today or an earlier date.');
    final add = source.isEmpty ? newName(wallet.text, db.wallets) : null;
    if (note.text.length > 90)
      throw const FormatException('Shorten the note to 90 characters.');
    return db.change(
      category: c,
      source: add,
      expense: Expense(
        widget.entry?.id ?? uid(),
        c.id,
        date,
        value,
        add ?? source,
        note.text.trim(),
      ),
    );
  }

  Future<void> submit([bool remove = false]) async {
    if (saving) return;
    if (remove &&
        !await confirm(
          context,
          expense ? 'Delete expense?' : 'Remove budget?',
          expense
              ? 'This removes the expense from your monthly total.'
              : 'This stops the budget and its reminder. Expenses and prior months stay unchanged.',
          expense ? 'Delete' : 'Remove',
        ))
      return;
    if (!mounted) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.save(draft(remove));
      if (mounted)
        Navigator.pop(
          context,
          remove
              ? 'removed'
              : expense
              ? date
              : budget && reminder
              ? 'enable'
              : 'saved',
        );
    } catch (e) {
      if (mounted)
        setState(() {
          saving = false;
          error = e is FormatException
              ? e.message
              : 'Could not save. Check device storage and try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = expense
        ? widget.entry != null
        : budget && (selected?.plan(widget.month) ?? 0) > 0;
    final title = switch (widget.mode) {
      Edit.expense => editable ? 'Edit expense' : 'Add expense',
      Edit.budget => editable ? 'Edit budget' : 'Set budget',
      Edit.category => 'New category',
      Edit.source => 'Add payment source',
    };
    final action = switch (widget.mode) {
      Edit.expense => editable ? 'Save changes' : 'Save expense',
      Edit.budget => 'Save budget',
      Edit.category => 'Add category',
      Edit.source => 'Add source',
    };
    final choices = {for (final c in db.cats) c.id: c.name};
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children:
                    [
                          if (expense || budget) ...[
                            dropdown(
                              'Category',
                              cat,
                              {
                                '': 'Choose a category',
                                ...choices,
                                '+': '+ New category',
                              },
                              (v) => setState(() {
                                cat = v;
                                if (budget) loadBudget();
                              }),
                            ),
                          ],
                          if (cat == '+' || widget.mode == Edit.category)
                            TextField(
                              controller: name,
                              maxLength: 28,
                              decoration: const InputDecoration(
                                labelText: 'Category name',
                                hintText: 'e.g. School',
                              ),
                            ),
                          if (expense || budget)
                            TextField(
                              controller: amount,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: Theme.of(context).textTheme.headlineSmall,
                              decoration: InputDecoration(
                                prefixText: '₱ ',
                                labelText: expense
                                    ? 'Amount'
                                    : 'Monthly allocation',
                                hintText: '0.00',
                              ),
                            ),
                          if (expense) ...[
                            OutlinedButton.icon(
                              onPressed: chooseDate,
                              icon: const Icon(Icons.calendar_today_outlined),
                              label: Text(
                                MaterialLocalizations.of(
                                      context,
                                    ).formatMediumDate(DateTime.parse(date)) +
                                    ' · ' +
                                    date.substring(0, 4),
                              ),
                            ),
                            dropdown('Paid from', source, {
                              for (final w in db.wallets) w: w,
                              '': '+ New source',
                            }, (v) => setState(() => source = v)),
                          ],
                          if (widget.mode == Edit.source ||
                              (expense && source.isEmpty))
                            TextField(
                              controller: wallet,
                              maxLength: 28,
                              decoration: const InputDecoration(
                                labelText: 'Payment source',
                                helperText:
                                    'Use a nickname only. Never enter bank credentials.',
                                helperMaxLines: 2,
                              ),
                            ),
                          if (expense)
                            TextField(
                              controller: note,
                              maxLength: 90,
                              decoration: const InputDecoration(
                                labelText: 'Note (optional)',
                                hintText: 'Weekly groceries',
                              ),
                            ),
                          if (budget) ...[
                            const Text(
                              'Repeats from this month onward. Past months stay the same.',
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: reminder,
                              onChanged: (v) => setState(() => reminder = v),
                              title: const Text('Monthly reminder'),
                            ),
                            if (reminder) ...[
                              dropdown(
                                'Day of month',
                                schedule.day.toString(),
                                {
                                  for (int i = 1; i <= 31; i++)
                                    i.toString(): 'Day ' + i.toString(),
                                },
                                (v) => setState(
                                  () => schedule = Alert(
                                    int.parse(v),
                                    schedule.time,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: chooseTime,
                                icon: const Icon(Icons.schedule),
                                label: Text('Time · ' + schedule.time),
                              ),
                              Text(
                                nextLabel(context, schedule),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const Text(
                                'Shorter months use their last day. Android may delay alerts.',
                              ),
                            ],
                          ],
                          if (error != null)
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          FilledButton(
                            onPressed: saving ? null : () => submit(),
                            child: Text(saving ? 'Saving…' : action),
                          ),
                          if (editable)
                            TextButton(
                              onPressed: saving ? null : () => submit(true),
                              child: Text(
                                expense ? 'Delete expense' : 'Remove budget',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                        ]
                        .map(
                          (w) => Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: w,
                          ),
                        )
                        .toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
