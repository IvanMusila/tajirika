import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../models/api_models.dart';

// ── Core service ───────────────────────────────────────────────────────────
final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

// ── Dashboard ──────────────────────────────────────────────────────────────
final dashboardProvider = FutureProvider<DashboardResponse>((ref) {
  return ref.watch(apiServiceProvider).getDashboard();
});

// ── Transactions ───────────────────────────────────────────────────────────
// Parameters: (category filter, search query)
typedef TxParams = ({String category, String search});

final transactionsProvider =
    FutureProvider.autoDispose.family<TransactionListResponse, TxParams>(
  (ref, params) {
    return ref.watch(apiServiceProvider).getTransactions(
          category: params.category == 'all' ? null : params.category,
          search: params.search.isEmpty ? null : params.search,
          limit: 100,
        );
  },
);

// ── Forecast ───────────────────────────────────────────────────────────────
final forecastProvider = FutureProvider<ForecastResponse>((ref) {
  return ref.watch(apiServiceProvider).getForecast();
});

// ── Anomalies ──────────────────────────────────────────────────────────────
/// Spending alerts. Argument: true = dismissed, false = active.
final alertsProvider =
    FutureProvider.autoDispose.family<List<AnomalyModel>, bool>((ref, dismissed) {
  return ref.watch(apiServiceProvider).getAnomalies(acknowledged: dismissed);
});

// ── Merchants ──────────────────────────────────────────────────────────────
final merchantsProvider = FutureProvider.autoDispose<List<MerchantModel>>((ref) {
  return ref.watch(apiServiceProvider).getMerchants();
});
