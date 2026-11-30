import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/models/api_models.dart';
import '../../../core/providers/api_providers.dart';
import '../../../core/utils/category_utils.dart';
import '../../../router/app_router.dart';
import '../../../shared/widgets/filter_pill.dart';

enum _TypeFilter { all, transaction, weekly }

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  bool _showDismissed = false;
  _TypeFilter _filter = _TypeFilter.all;
  bool _scanning = false;
  final Set<String> _busy = {};

  static const _severityRank = {'high': 0, 'medium': 1, 'low': 2};

  void _refreshAll() {
    ref.invalidate(alertsProvider);
    ref.invalidate(dashboardProvider); // its alert card shows active alerts
  }

  Future<void> _dismiss(AnomalyModel a) async {
    setState(() => _busy.add(a.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(apiServiceProvider).acknowledgeAnomaly(a.id);
      _refreshAll();
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Could not dismiss: $e'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _busy.remove(a.id));
    }
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(apiServiceProvider).scanAnomalies();
      _refreshAll();
      messenger.showSnackBar(const SnackBar(
        content: Text('Scan complete'),
        backgroundColor: AppColors.primary,
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Scan failed: $e'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  List<AnomalyModel> _apply(List<AnomalyModel> all) {
    final list = all.where((a) => switch (_filter) {
          _TypeFilter.all => true,
          _TypeFilter.transaction => a.alertType == 'transaction',
          _TypeFilter.weekly => a.alertType == 'weekly_category',
        }).toList();
    list.sort((x, y) {
      final s = (_severityRank[x.severity] ?? 3)
          .compareTo(_severityRank[y.severity] ?? 3);
      return s != 0 ? s : y.amount.compareTo(x.amount);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(alertsProvider(_showDismissed));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.dashboard),
        ),
        title: Text('Spending alerts', style: AppTextStyles.headingSmall),
        actions: [
          IconButton(
            tooltip: 'Scan for new alerts',
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  )
                : const Icon(Icons.radar_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Active')),
                ButtonSegment(value: true, label: Text('Dismissed')),
              ],
              selected: {_showDismissed},
              showSelectedIcon: false,
              onSelectionChanged: (s) =>
                  setState(() => _showDismissed = s.first),
            ),
          ),
          FilterPillRow<_TypeFilter>(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            options: const [
              ('All', _TypeFilter.all),
              ('Unusual payments', _TypeFilter.transaction),
              ('Weekly spikes', _TypeFilter.weekly),
            ],
            selected: _filter,
            onSelected: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: async.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
              error: (e, _) => Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Could not load alerts',
                      style: AppTextStyles.headingSmall),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(alertsProvider),
                    child: const Text('Retry'),
                  ),
                ]),
              ),
              data: (all) {
                final shown = _apply(all);
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async => ref.invalidate(alertsProvider),
                  child: shown.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 80),
                          Icon(
                            _showDismissed
                                ? Icons.inbox_outlined
                                : Icons.check_circle_outline_rounded,
                            size: 48,
                            color: AppColors.textHint,
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: Text(
                              _showDismissed
                                  ? 'No dismissed alerts'
                                  : 'No active alerts — nice!',
                              style: AppTextStyles.bodyMedium,
                            ),
                          ),
                        ])
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                          itemCount: shown.length + 1,
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '${shown.length} '
                                  '${shown.length == 1 ? 'alert' : 'alerts'}',
                                  style: AppTextStyles.labelSmall,
                                ),
                              );
                            }
                            final a = shown[i - 1];
                            return _AlertCard(
                              alert: a,
                              busy: _busy.contains(a.id),
                              onDismiss:
                                  _showDismissed ? null : () => _dismiss(a),
                            );
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final AnomalyModel alert;
  final bool busy;
  final VoidCallback? onDismiss;

  const _AlertCard({required this.alert, required this.busy, this.onDismiss});

  Color get _severityColor => switch (alert.severity) {
        'high' => AppColors.error,
        'medium' => AppColors.warning,
        _ => AppColors.textSecondary,
      };

  bool get _isWeekly => alert.alertType == 'weekly_category';

  String get _title {
    if (_isWeekly) {
      return '${CategoryUtils.label(alert.category)} spending spike';
    }
    return alert.merchantName.isEmpty ? 'Unusual payment' : alert.merchantName;
  }

  /// Weekly alerts store "weekly_<category>_<week>" as their receipt key.
  String? get _when {
    if (_isWeekly) {
      final week = alert.receiptNo.split('_').last;
      return week.isEmpty ? null : 'Week $week';
    }
    return alert.receiptNo.isEmpty ? null : 'Receipt ${alert.receiptNo}';
  }

  @override
  Widget build(BuildContext context) {
    final reasons = alert.description
        .split(' | ')
        .map((r) => r.trim())
        .where((r) => r.isNotEmpty)
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: _severityColor, width: 4)),
        boxShadow: const [
          BoxShadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              _isWeekly ? Icons.bar_chart_rounded : Icons.warning_amber_rounded,
              color: _severityColor,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headingSmall.copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              CategoryUtils.formatAmount(alert.amount),
              style: AppTextStyles.headingSmall.copyWith(fontSize: 14),
            ),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [
            _Pill(alert.severity.toUpperCase(), _severityColor),
            _Pill(CategoryUtils.label(alert.category),
                CategoryUtils.color(alert.category)),
            if (_when != null) _Pill(_when!, AppColors.textSecondary),
          ]),
          const SizedBox(height: 10),
          ...reasons.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(
                      child: Text(r,
                          style:
                              AppTextStyles.bodyMedium.copyWith(fontSize: 12)),
                    ),
                  ],
                ),
              )),
          if (onDismiss != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onDismiss,
                icon: busy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: const Text('Dismiss'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: AppTextStyles.labelSmall
              .copyWith(color: color, fontSize: 10, fontWeight: FontWeight.w600),
        ),
      );
}
