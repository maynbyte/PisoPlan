import 'dart:async';
import 'package:flutter/material.dart';
import 'dashboard.dart';
import 'editor.dart';
import 'ledger.dart';
import 'local.dart';

void main() => runApp(const PisoPlan());

class PisoPlan extends StatelessWidget {
  const PisoPlan({super.key});
  @override
  Widget build(BuildContext context) {
    const background = Color(0xfff6f7fb);
    return MaterialApp(
      title: 'PisoPlan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brand, primary: brand),
        scaffoldBackgroundColor: background,
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: Color(0xff222340),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          height: 70,
          indicatorColor: Color(0xffe8e5ff),
        ),
      ),
      home: const Overview(),
    );
  }
}

class Overview extends StatefulWidget {
  const Overview({super.key});
  @override
  State<Overview> createState() => _OverviewState();
}

class _OverviewState extends State<Overview> with WidgetsBindingObserver {
  final local = Local();
  final scroll = ScrollController();
  late Ledger db;
  bool ready = false,
      failed = false,
      enabled = false,
      busy = false,
      alarmOk = true;
  String month = currentMonth, last = currentMonth, cat = '', wallet = '';
  int tab = 0, historyKey = 0;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Local.channel.setMethodCallHandler((call) async {
      if (!ready) return;
      if (call.method == 'budgetTap') await handleTap();
      if (call.method == 'permissionsChanged') await checkAlerts();
    });
    timer = Timer.periodic(const Duration(minutes: 1), (_) => rollover());
    load();
  }

  @override
  void dispose() {
    timer.cancel();
    scroll.dispose();
    Local.channel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ready) {
      rollover();
      checkAlerts();
    }
  }

  void rollover() {
    if (last == currentMonth) return;
    if (month == last) setState(() => month = currentMonth);
    last = currentMonth;
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> load() async {
    try {
      final value = await local.load();
      if (!mounted) return;
      setState(() {
        db = value;
        ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
      return;
    }
    await handleTap();
    await checkAlerts(reschedule: true);
  }

  Future<void> handleTap() async {
    try {
      if (await local.flag('openBudgets') && mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        go(1, period: currentMonth);
      }
    } catch (_) {
      message('Open Budgets to check your reminders.');
    }
  }

  Future<void> checkAlerts({bool reschedule = false}) async {
    try {
      final on = await local.flag('notifications');
      final ok = reschedule ? await local.flag('refresh') : alarmOk;
      if (mounted)
        setState(() {
          enabled = on;
          alarmOk = ok;
        });
    } catch (_) {
      if (mounted) setState(() => alarmOk = false);
    }
  }

  Future<void> alertAction(String method) async {
    try {
      await local.run(method);
    } catch (_) {
      message('Check Android notification settings.');
    }
  }

  void go(int index, {String? period, String category = ''}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      tab = index;
      month = period ?? month;
      cat = category;
      wallet = '';
      historyKey++;
    });
  }

  Future<void> save(Ledger next, {bool restore = false}) async {
    final ok = await local.save(next, restore: restore);
    if (mounted)
      setState(() {
        db = next;
        alarmOk = ok;
      });
  }

  Future<void> edit(Edit mode, {Category? category, Expense? entry}) async {
    if (busy) return;
    if (mode == Edit.budget && month != currentMonth) {
      go(2, category: category?.id ?? '');
      return;
    }
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Editor(
          ledger: db,
          mode: mode,
          month: month,
          entry: entry,
          category: category?.id ?? (mode == Edit.expense ? cat : ''),
          wallet: wallet,
          save: save,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (mode == Edit.expense && result != 'removed')
      go(tab == 2 ? 2 : 0, period: result.substring(0, 7));
    message(
      result == 'removed'
          ? 'Removed'
          : mode == Edit.expense
          ? 'Expense saved'
          : mode == Edit.budget
          ? 'Budget saved'
          : 'Added',
    );
    if (result == 'enable' && !enabled) await alertAction('enable');
  }

  Future<void> document(bool restore) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!restore) {
        if (await local.export(db)) message('Backup saved');
        return;
      }
      final replacement = await local.pick();
      if (replacement == null || !mounted) return;
      if (!await confirm(
        context,
        'Replace all records?',
        'This backup contains ' +
            replacement.items.length.toString() +
            ' expenses. It will replace all current expenses, budgets, payment sources and reminders.',
        'Restore and replace',
      ))
        return;
      await save(replacement, restore: true);
      if (!mounted) return;
      go(0, period: currentMonth);
      message('Backup restored');
      if (!enabled && db.cats.any((c) => c.rem != null))
        await alertAction('enable');
    } on FormatException catch (e) {
      message(e.message);
    } catch (_) {
      message(
        'Could not read or save the file. Check storage and the 12 MB limit.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reminders() async {
    final now = DateTime.now();
    final alerts = db.cats.where((c) => c.rem != null).toList()
      ..sort((a, b) => a.rem!.next(now).compareTo(b.rem!.next(now)));
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              'Monthly reminders',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, enabled ? 'test' : 'enable'),
              icon: const Icon(Icons.notifications_outlined),
              label: Text(
                enabled
                    ? 'Send a test notification'
                    : 'Enable Android notifications',
              ),
            ),
            if (alerts.isEmpty)
              const Text(
                'Set a monthly budget and turn on its reminder to get an alert.',
              ),
            for (final c in alerts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: symbol(c),
                title: Text(c.name + ' · ' + money(c.plan(currentMonth))),
                subtitle: Text(nextLabel(ctx, c.rem!)),
                onTap: () => Navigator.pop(ctx, 'cat:' + c.id),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text('Reminders do not make payments or add expenses.'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'new'),
              child: const Text('Set a budget or reminder'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'test' || choice == 'enable') {
      await alertAction(choice);
      return;
    }
    go(1, period: currentMonth);
    await edit(
      Edit.budget,
      category: choice == 'new' ? null : db.byId[choice.substring(4)],
    );
  }

  Widget monthBar() {
    final date = DateTime.parse(month + '-01');
    final loc = MaterialLocalizations.of(context);
    void step(int offset) =>
        go(tab, period: monthOf(DateTime(date.year, date.month + offset)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: month == '1900-01' ? null : () => step(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: TextButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text(loc.formatMonthYear(date)),
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  helpText: 'Choose a date in the month',
                  initialDate: date,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                );
                if (d != null && mounted) go(tab, period: monthOf(d));
              },
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: month == currentMonth ? null : () => step(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  List<Widget> overview(Summary s) {
    final active = db.cats.where((c) => c.plan(month) > 0).toList();
    final current = month == currentMonth;
    Widget row(Category c) =>
        BudgetRow(c, s, () => edit(Edit.budget, category: c));
    if (tab == 1)
      return [
        panel([
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Monthly allocation'),
                fit(
                  money(s.budget),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  current
                      ? 'Tap a category to change its budget or reminder. Budgets repeat each month.'
                      : 'Past budgets are read-only. Tap a category to see its expenses.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      current ? edit(Edit.budget) : go(1, period: currentMonth),
                  child: Text(current ? 'Set budget' : 'Go to this month'),
                ),
              ],
            ),
          ),
        ]),
        if (active.isNotEmpty) ...[
          heading('Planned'),
          panel(active.map(row).toList()),
        ],
        heading(
          'Without a budget',
          current
              ? TextButton(
                  onPressed: () => edit(Edit.category),
                  child: const Text('New category'),
                )
              : null,
        ),
        panel([
          for (final c in db.cats)
            if (c.plan(month) == 0) row(c),
        ]),
      ];
    double fraction(Category c) => (s.used[c.id] ?? 0) / c.plan(month);
    active.sort((a, b) => fraction(b).compareTo(fraction(a)));
    return [
      Balance(
        s,
        () => current ? edit(Edit.budget) : go(0, period: currentMonth),
      ),
      if (active.isNotEmpty) ...[
        heading(
          'Category budgets',
          TextButton(onPressed: () => go(1), child: const Text('See all')),
        ),
        panel(active.take(3).map(row).toList()),
      ] else if (current) ...[
        heading('Start a budget'),
        Row(
          children: [
            for (final i in [0, 1, 3])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => edit(Edit.budget, category: db.cats[i]),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            symbol(db.cats[i]),
                            const SizedBox(height: 8),
                            fit(db.cats[i].name),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
      if (s.unplanned > 0)
        TextButton(
          onPressed: () => go(1),
          child: Text(
            money(s.unplanned) + ' spent in categories without a budget',
          ),
        ),
      heading(
        'Recent expenses',
        s.items.isEmpty
            ? null
            : TextButton(onPressed: () => go(2), child: const Text('See all')),
      ),
      if (s.items.isEmpty)
        panel([
          const SizedBox(height: 20),
          const Text('No expenses yet'),
          TextButton(
            onPressed: () => edit(Edit.expense),
            child: const Text('Add expense'),
          ),
        ])
      else
        panel([
          for (final e in s.items.take(5))
            TransactionRow(db, e, () => edit(Edit.expense, entry: e)),
        ]),
    ];
  }

  List<Widget> more() {
    Widget option(IconData icon, String title, VoidCallback tap) => ListTile(
      leading: Icon(icon, color: brand),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: tap,
    );
    return [
      heading('Personalize'),
      panel([
        option(Icons.notifications_outlined, 'Monthly reminders', reminders),
        option(
          Icons.sell_outlined,
          'Add a category',
          () => edit(Edit.category),
        ),
        option(
          Icons.account_balance_wallet_outlined,
          'Add a payment source',
          () => edit(Edit.source),
        ),
      ]),
      heading('Your data'),
      panel([
        option(
          Icons.file_download_outlined,
          'Save a backup',
          () => document(false),
        ),
        option(
          Icons.file_upload_outlined,
          'Restore a backup',
          () => document(true),
        ),
      ]),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Records stay on this device. Save a backup before clearing app data or uninstalling. JSON backups are unencrypted. Keep them private.',
        ),
      ),
      const Center(child: Text('PisoPlan 1.1 · Philippine peso (PHP)')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!ready)
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: failed
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'PisoPlan could not open your records. No records were replaced. Check storage before retrying.',
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() => failed = false);
                            load();
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      );
    final s = Summary(db, month);
    final hasReminder = db.cats.any((c) => c.rem != null);
    return PopScope(
      canPop: tab == 0 && month == currentMonth,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0, period: currentMonth);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(['PisoPlan', 'Budgets', 'History', 'More'][tab]),
          actions: [
            IconButton(
              tooltip: 'Reminders',
              onPressed: reminders,
              icon: Badge(
                isLabelVisible: hasReminder,
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                children: [
                  if (busy) const Text('Backup in progress…'),
                  if (!alarmOk)
                    TextButton(
                      onPressed: () => checkAlerts(reschedule: true),
                      child: const Text(
                        'Could not schedule reminders. Tap to retry.',
                      ),
                    ),
                  if (hasReminder && !enabled)
                    TextButton(
                      onPressed: () => alertAction('enable'),
                      child: const Text(
                        'Notifications are off. Tap to enable reminders.',
                      ),
                    ),
                  if (tab != 3) monthBar(),
                  if (tab == 3)
                    ...more()
                  else if (tab == 2)
                    History(s, cat, (e) => edit(Edit.expense, entry: e), (
                      c,
                      w,
                    ) {
                      cat = c;
                      wallet = w;
                    }, key: ValueKey(historyKey))
                  else
                    ...overview(s),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Add expense',
          backgroundColor: brand,
          foregroundColor: Colors.white,
          onPressed: () => edit(Edit.expense),
          child: const Icon(Icons.add),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => go(i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              label: 'Budgets',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              label: 'History',
            ),
            NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
          ],
        ),
      ),
    );
  }
}
