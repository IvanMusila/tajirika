import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/providers/api_providers.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/sms_sync_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../router/app_router.dart';
import '../../auth/providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  bool _clearing = false;

  String _lastSyncedLabel(DateTime? t) {
    if (t == null) return 'Up to date';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final time = '$h:${t.minute.toString().padLeft(2, '0')} '
        '${t.hour < 12 ? 'AM' : 'PM'}';
    final diff = today.difference(day).inDays;
    final when = diff == 0
        ? 'Today'
        : diff == 1
            ? 'Yesterday'
            : '${t.day}/${t.month}/${t.year}';
    return 'Last synced: $when $time';
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _syncing = true);
    final outcome = await runSmsSync(ref);
    if (mounted) setState(() => _syncing = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(outcome.message),
        backgroundColor: switch (outcome.status) {
          SyncStatus.done => AppColors.primary,
          SyncStatus.failed => AppColors.error,
          _ => null,
        },
        action: outcome.status == SyncStatus.permissionBlocked
            ? SnackBarAction(label: 'Settings', onPressed: openAppSettings)
            : null,
      ));
  }

  Future<void> _toggleSmsSync(bool v) async {
    await ref.read(settingsProvider.notifier).setSmsAutoSync(v);
    if (!v) return;
    // Auto-sync never prompts, so ask for permission now while the user is here.
    final status = await Permission.sms.request();
    if (!mounted || status.isGranted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Auto-sync needs SMS permission'),
      action: status.isPermanentlyDenied
          ? SnackBarAction(label: 'Settings', onPressed: openAppSettings)
          : null,
    ));
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Log out?', style: AppTextStyles.headingSmall),
        content: Text(
          "You'll need your PIN to get back in. Your data stays saved.",
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Log out',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.primary)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    ref.read(authProvider.notifier).logout();
    // go() replaces the stack, so Back can't return into the app unlocked.
    context.go(AppRoutes.pinEntry);
  }

  Future<void> _clearData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text('Clear all data?', style: AppTextStyles.headingSmall),
        content: Text(
          'This deletes all your transactions, merchant labels, alerts and '
          'forecasts from the server, and resets your PIN and settings on '
          'this phone. This cannot be undone.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Clear data',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _clearing = true);
    try {
      // Server first: if it fails, keep the local PIN so the user isn't
      // signed out while their data is still on the server.
      await ref.read(apiServiceProvider).clearAllData();
    } catch (e) {
      if (mounted) setState(() => _clearing = false);
      messenger.showSnackBar(SnackBar(
        content: Text('Could not clear server data: $e'),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    await StorageService.clearAll();
    ref.invalidate(dashboardProvider);
    ref.invalidate(forecastProvider);
    ref.invalidate(transactionsProvider);
    ref.invalidate(merchantsProvider);
    await ref.read(settingsProvider.notifier).reload();
    if (context.mounted) context.go(AppRoutes.onboarding);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20).copyWith(bottom: 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              Text('Settings', style: AppTextStyles.headingLarge),
              const SizedBox(height: 4),
              Text('Manage your Tajirika preferences',
                  style: AppTextStyles.bodyMedium),

              const SizedBox(height: 28),

              // Profile section
              _SettingsSection(
                title: 'Account',
                children: [
                  _SettingsTile(
                    icon: Icons.lock_outline_rounded,
                    iconColor: AppColors.primary,
                    label: 'Change PIN',
                    showChevron: true,
                    onTap: () => context.go('${AppRoutes.pinSetup}?change=1'),
                  ),
                  const Divider(height: 1, color: AppColors.background, indent: 56),
                  _SettingsTile(
                    icon: Icons.logout_rounded,
                    iconColor: AppColors.textSecondary,
                    label: 'Log out',
                    subtitle: 'Lock the app — your PIN is needed to get back in',
                    onTap: () => _logout(context),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Data section
              _SettingsSection(
                title: 'Data & Sync',
                children: [
                  _SettingsToggleTile(
                    icon: Icons.sms_outlined,
                    iconColor: const Color(0xFF64B5F6),
                    label: 'SMS sync',
                    subtitle: 'Sync M-Pesa messages each time the app opens',
                    value: settings.smsAutoSync,
                    onChanged: _toggleSmsSync,
                  ),
                  const Divider(height: 1, color: AppColors.background, indent: 56),
                  _SettingsTile(
                    icon: Icons.sync_rounded,
                    iconColor: const Color(0xFF8BC4A0),
                    label: _syncing ? 'Syncing…' : 'Sync now',
                    subtitle: _lastSyncedLabel(settings.lastSynced),
                    onTap: _syncNow,
                    trailing: _syncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.primary),
                          )
                        : null,
                  ),
                  const Divider(height: 1, color: AppColors.background, indent: 56),
                  _SettingsToggleTile(
                    icon: Icons.notifications_none_rounded,
                    iconColor: const Color(0xFFFFB74D),
                    label: 'Spending alerts',
                    subtitle: 'Show unusual-spending alerts on the dashboard',
                    value: settings.spendingAlerts,
                    onChanged: (v) =>
                        ref.read(settingsProvider.notifier).setSpendingAlerts(v),
                  ),
                  const Divider(height: 1, color: AppColors.background, indent: 56),
                  _SettingsTile(
                    icon: Icons.warning_amber_rounded,
                    iconColor: AppColors.warning,
                    label: 'View alerts',
                    subtitle: 'Unusual payments and weekly spending spikes',
                    showChevron: true,
                    onTap: () => context.push(AppRoutes.alerts),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Merchant labels
              _SettingsSection(
                title: 'Merchants',
                children: [
                  _SettingsTile(
                    icon: Icons.storefront_outlined,
                    iconColor: const Color(0xFFBA68C8),
                    label: 'Merchant labels',
                    subtitle: 'View and edit merchant categories',
                    onTap: () => context.go(AppRoutes.merchantLabels),
                    showChevron: true,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // About section
              _SettingsSection(
                title: 'About',
                children: [
                  _SettingsTile(
                    icon: Icons.info_outline_rounded,
                    iconColor: AppColors.textSecondary,
                    label: 'How the AI works',
                    onTap: () => _showHowItWorks(context),
                    showChevron: true,
                  ),
                  const Divider(height: 1, color: AppColors.background, indent: 56),
                  const _SettingsTile(
                    icon: Icons.tag_rounded,
                    iconColor: AppColors.textSecondary,
                    label: 'Version',
                    subtitle: 'Tajirika v1.0.0',
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Danger zone
              _SettingsSection(
                title: 'Danger zone',
                children: [
                  _SettingsTile(
                    icon: Icons.delete_outline_rounded,
                    iconColor: AppColors.error,
                    label: _clearing ? 'Clearing…' : 'Clear all data',
                    labelColor: AppColors.error,
                    subtitle: 'Permanently delete everything',
                    onTap: _clearing ? null : () => _clearData(context),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Footer
              Center(
                child: Text(
                  'Made with care in Nairobi 🇰🇪',
                  style: AppTextStyles.labelSmall,
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  void _showHowItWorks(BuildContext context) {
    showModalBottomSheet(
      context: context,
      // Open above the shell so the floating nav pill doesn't cover it.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.of(ctx).viewPadding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('How Tajirika AI works',
                style: AppTextStyles.headingSmall),
            const SizedBox(height: 16),
            const _HowItWorksItem(
              icon: Icons.phone_android_outlined,
              title: 'Reads on your phone',
              body:
                  'Your M-Pesa messages are read and parsed directly on your device. Nothing leaves your phone unprocessed.',
            ),
            const SizedBox(height: 12),
            const _HowItWorksItem(
              icon: Icons.category_outlined,
              title: 'AI categorization',
              body:
                  'A machine learning model trained on Kenyan spending patterns assigns categories to each transaction.',
            ),
            const SizedBox(height: 12),
            const _HowItWorksItem(
              icon: Icons.trending_up_rounded,
              title: 'Forecasting',
              body:
                  'Prophet, a time-series forecasting model, projects your future spend and calculates how long your money lasts.',
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _HowItWorksItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _HowItWorksItem({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primaryDark, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTextStyles.headingSmall.copyWith(fontSize: 14)),
              const SizedBox(height: 2),
              Text(body, style: AppTextStyles.bodyMedium.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// Reusable Settings Widgets
// ─────────────────────────────────────────────

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title, style: AppTextStyles.labelSmall),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadow,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final Color? labelColor;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool showChevron;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.labelColor,
    this.subtitle,
    this.onTap,
    this.showChevron = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.headingSmall.copyWith(
                      fontSize: 14,
                      color: labelColor ?? AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style:
                          AppTextStyles.labelSmall.copyWith(fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
            if (showChevron)
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsToggleTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style:
                      AppTextStyles.headingSmall.copyWith(fontSize: 14),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTextStyles.labelSmall.copyWith(fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primaryLight,
          ),
        ],
      ),
    );
  }
}
