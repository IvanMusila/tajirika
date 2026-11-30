import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/auth/screens/onboarding_screen.dart';
import '../features/auth/screens/pin_setup_screen.dart';
import '../features/auth/screens/pin_entry_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/transactions/screens/transactions_screen.dart';
import '../features/categories/screens/categories_screen.dart';
import '../features/forecast/screens/forecast_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/settings/screens/merchant_labels_screen.dart';
import '../features/alerts/screens/alerts_screen.dart';
import '../core/constants/app_colors.dart';

// Route name constants
class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String pinSetup = '/pin-setup';
  static const String pinEntry = '/pin-entry';
  static const String dashboard = '/dashboard';
  static const String transactions = '/transactions';
  static const String categories = '/categories';
  static const String forecast = '/forecast';
  static const String settings = '/settings';
  static const String merchantLabels = '/settings/merchants';
  static const String alerts = '/dashboard/alerts';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.pinSetup,
        builder: (context, state) => PinSetupScreen(
          isChange: state.uri.queryParameters['change'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.pinEntry,
        builder: (context, state) => const PinEntryScreen(),
      ),
      // Main app shell with bottom navigation
      ShellRoute(
        builder: (context, state, child) {
          return MainShell(location: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (context, state) => const DashboardScreen(),
            routes: [
              GoRoute(
                path: 'alerts',
                builder: (context, state) => const AlertsScreen(),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.transactions,
            builder: (context, state) => const TransactionsScreen(),
          ),
          GoRoute(
            path: AppRoutes.categories,
            builder: (context, state) => const CategoriesScreen(),
          ),
          GoRoute(
            path: AppRoutes.forecast,
            builder: (context, state) => const ForecastScreen(),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'merchants',
                builder: (context, state) => const MerchantLabelsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

// Bottom navigation shell
class MainShell extends StatefulWidget {
  final Widget child;
  final String location;
  const MainShell({super.key, required this.child, required this.location});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // Derived from the current route so the right tab is highlighted after
  // navigating in from outside the shell (e.g. back from Change PIN).
  int get _currentIndex {
    final loc = widget.location;
    final i = _routes.indexWhere((r) => loc == r || loc.startsWith('$r/'));
    return i < 0 ? 0 : i;
  }

  void _onTap(int index) => context.go(_routes[index]);

  final List<String> _routes = [
    AppRoutes.dashboard,
    AppRoutes.transactions,
    AppRoutes.categories,
    AppRoutes.forecast,
    AppRoutes.settings,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Page content fills entire screen
          widget.child,

          // Pill floats at the bottom
          Positioned(
            bottom: 28,
            left: 16,
            right: 16,
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.navBackground.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(50),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 24,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavItem(
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                    label: 'Home',
                    isSelected: _currentIndex == 0,
                    onTap: () => _onTap(0),
                  ),
                  _NavItem(
                    icon: Icons.receipt_long_outlined,
                    selectedIcon: Icons.receipt_long_rounded,
                    label: 'Transactions',
                    isSelected: _currentIndex == 1,
                    onTap: () => _onTap(1),
                  ),
                  _NavItem(
                    icon: Icons.donut_large_outlined,
                    selectedIcon: Icons.donut_large_rounded,
                    label: 'Categories',
                    isSelected: _currentIndex == 2,
                    onTap: () => _onTap(2),
                  ),
                  _NavItem(
                    icon: Icons.trending_up_outlined,
                    selectedIcon: Icons.trending_up_rounded,
                    label: 'Forecast',
                    isSelected: _currentIndex == 3,
                    onTap: () => _onTap(3),
                  ),
                  _NavItem(
                    icon: Icons.settings_outlined,
                    selectedIcon: Icons.settings_rounded,
                    label: 'Settings',
                    isSelected: _currentIndex == 4,
                    onTap: () => _onTap(4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(50),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? selectedIcon : icon,
              size: 20,
              color: isSelected
                  ? AppColors.primary
                  : AppColors.navUnselected.withValues(alpha: 0.8),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: isSelected
                  ? Row(
                      children: [
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
