import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/sms_sync_service.dart';
import '../services/storage_service.dart';
import 'api_providers.dart';

class AppSettings {
  final bool smsAutoSync;
  final bool spendingAlerts;
  final DateTime? lastSynced;

  const AppSettings({
    this.smsAutoSync = true,
    this.spendingAlerts = true,
    this.lastSynced,
  });

  AppSettings copyWith({bool? smsAutoSync, bool? spendingAlerts, DateTime? lastSynced}) =>
      AppSettings(
        smsAutoSync: smsAutoSync ?? this.smsAutoSync,
        spendingAlerts: spendingAlerts ?? this.spendingAlerts,
        lastSynced: lastSynced ?? this.lastSynced,
      );
}

/// User preferences, persisted in SharedPreferences.
class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings()) {
    reload();
  }

  Future<void> reload() async {
    state = AppSettings(
      smsAutoSync: await StorageService.getSmsAutoSync(),
      spendingAlerts: await StorageService.getSpendingAlerts(),
      lastSynced: await StorageService.getLastSynced(),
    );
  }

  Future<void> setSmsAutoSync(bool v) async {
    state = state.copyWith(smsAutoSync: v);
    await StorageService.setSmsAutoSync(v);
  }

  Future<void> setSpendingAlerts(bool v) async {
    state = state.copyWith(spendingAlerts: v);
    await StorageService.setSpendingAlerts(v);
  }

  void markSynced(DateTime t) => state = state.copyWith(lastSynced: t);
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) => SettingsNotifier());

/// Runs a sync and refreshes everything that depends on transactions.
Future<SyncOutcome> runSmsSync(WidgetRef ref, {bool interactive = true}) async {
  final outcome = await SmsSyncService.sync(
    ref.read(apiServiceProvider),
    interactive: interactive,
  );
  if (outcome.status == SyncStatus.done) {
    ref.read(settingsProvider.notifier).markSynced(DateTime.now());
    if (outcome.synced > 0) {
      ref.invalidate(dashboardProvider);
      ref.invalidate(forecastProvider);
      ref.invalidate(transactionsProvider);
    }
  }
  return outcome;
}

/// Auto-sync once per app session when "SMS sync" is on. Never prompts for
/// permission — if it hasn't been granted, this quietly does nothing.
final startupSyncProvider = FutureProvider<SyncOutcome?>((ref) async {
  final enabled = await StorageService.getSmsAutoSync();
  if (!enabled) return null;
  final outcome =
      await SmsSyncService.sync(ref.read(apiServiceProvider), interactive: false);
  if (outcome.status == SyncStatus.done) {
    ref.read(settingsProvider.notifier).markSynced(DateTime.now());
    if (outcome.synced > 0) {
      ref.invalidate(dashboardProvider);
      ref.invalidate(forecastProvider);
      ref.invalidate(transactionsProvider);
    }
  }
  return outcome;
});
