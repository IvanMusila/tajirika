import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/models/api_models.dart';
import '../../../core/providers/api_providers.dart';
import '../../../core/utils/category_utils.dart';
import '../../../router/app_router.dart';

const _kCategories = [
  'necessity', 'convenience', 'social', 'aspirational', 'invisible',
];

class MerchantLabelsScreen extends ConsumerStatefulWidget {
  const MerchantLabelsScreen({super.key});

  @override
  ConsumerState<MerchantLabelsScreen> createState() =>
      _MerchantLabelsScreenState();
}

class _MerchantLabelsScreenState extends ConsumerState<MerchantLabelsScreen> {
  String _search = '';

  void _refreshDependents() {
    ref.invalidate(merchantsProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(forecastProvider);
    ref.invalidate(transactionsProvider);
  }

  Future<void> _edit(MerchantModel m) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.merchantName, style: AppTextStyles.headingSmall),
              const SizedBox(height: 4),
              Text(
                'Applies to all ${m.txCount} transactions and future syncs',
                style: AppTextStyles.labelSmall,
              ),
              const SizedBox(height: 12),
              ..._kCategories.map((c) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(CategoryUtils.icon(c),
                        color: CategoryUtils.color(c)),
                    title: Text(CategoryUtils.label(c)),
                    trailing: c == m.category
                        ? const Icon(Icons.check_rounded,
                            color: AppColors.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, c),
                  )),
              if (m.saved)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.undo_rounded,
                      color: AppColors.textSecondary),
                  title: const Text('Forget saved label'),
                  subtitle: const Text('Future transactions use automatic categories'),
                  onTap: () => Navigator.pop(ctx, '__forget__'),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == m.category && m.saved) return;

    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(apiServiceProvider);
    try {
      if (choice == '__forget__') {
        await api.forgetMerchant(m.merchantId);
        messenger.showSnackBar(
            SnackBar(content: Text('Forgot label for ${m.merchantName}')));
      } else {
        await api.updateMerchant(m.merchantId, choice);
        messenger.showSnackBar(SnackBar(
          content: Text(
              '${m.merchantName} → ${CategoryUtils.label(choice)}'),
          backgroundColor: AppColors.primary,
        ));
      }
      _refreshDependents();
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Could not update: $e'),
        backgroundColor: AppColors.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(merchantsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(AppRoutes.settings),
        ),
        title: Text('Merchant labels', style: AppTextStyles.headingSmall),
      ),
      body: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Could not load merchants', style: AppTextStyles.headingSmall),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref.invalidate(merchantsProvider),
              child: const Text('Retry'),
            ),
          ]),
        ),
        data: (merchants) {
          final q = _search.toLowerCase();
          final shown = q.isEmpty
              ? merchants
              : merchants
                  .where((m) => m.merchantName.toLowerCase().contains(q))
                  .toList();
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.invalidate(merchantsProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              children: [
                Text(
                  'Tap a merchant to change its category. Pinned labels '
                  'also apply to future transactions.',
                  style: AppTextStyles.bodyMedium.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search merchants',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 12),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Center(
                      child: Text(
                        merchants.isEmpty
                            ? 'No merchants yet — sync some transactions first'
                            : 'No merchants match "$_search"',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                  ),
                ...shown.map((m) => _MerchantTile(merchant: m, onTap: () => _edit(m))),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MerchantTile extends StatelessWidget {
  final MerchantModel merchant;
  final VoidCallback onTap;
  const _MerchantTile({required this.merchant, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = CategoryUtils.color(merchant.category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(CategoryUtils.icon(merchant.category),
                    color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      merchant.merchantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headingSmall.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${merchant.txCount} payments · '
                      '${CategoryUtils.formatAmount(merchant.totalAmount)}',
                      style: AppTextStyles.labelSmall.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (merchant.saved)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.push_pin_rounded,
                      size: 14, color: AppColors.textSecondary),
                ),
              Text(
                CategoryUtils.label(merchant.category),
                style: AppTextStyles.labelSmall
                    .copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
