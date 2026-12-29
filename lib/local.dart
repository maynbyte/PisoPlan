import 'package:flutter/services.dart';
import 'ledger.dart';

class Local {
  static const channel = MethodChannel('pisoplan/local');

  Future<Ledger> load() async {
    final raw = await channel.invokeMethod<String>('load');
    if (raw != null) return Ledger.decode(raw, external: false);
    final legacy = await channel.invokeMethod<String>('legacy');
    if (legacy == null || legacy.isEmpty) return Ledger.fresh();
    final ledger = Ledger.decode(legacy, external: false);
    await save(ledger);
    return ledger;
  }

  Future<bool> save(Ledger value, {bool restore = false}) async =>
      await channel.invokeMethod<bool>(
        restore ? 'restore' : 'store',
        value.encode(),
      ) ??
      false;
  Future<Ledger?> pick() async {
    final raw = await channel.invokeMethod<String>('import');
    return raw == null ? null : Ledger.decode(raw);
  }

  Future<bool> export(Ledger value) async =>
      await channel.invokeMethod<bool>('export', value.encode()) ?? false;
  Future<bool> flag(String method) async =>
      await channel.invokeMethod<bool>(method) ?? false;
  Future<void> run(String method) => channel.invokeMethod<void>(method);
}
