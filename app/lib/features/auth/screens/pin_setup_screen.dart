import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/pin_keypad.dart';
import '../../../core/services/storage_service.dart';
import '../providers/auth_provider.dart';
import '../../../router/app_router.dart';

class PinSetupScreen extends ConsumerStatefulWidget {
  /// true when opened from Settings → Change PIN: verifies the current PIN
  /// first and returns to Settings when done.
  final bool isChange;
  const PinSetupScreen({super.key, this.isChange = false});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  String _pin = '';
  String _confirmPin = '';
  bool _isConfirming = false;
  String _errorMessage = '';
  String _currentPin = '';
  late bool _isVerifying = widget.isChange;

  Future<void> _verifyCurrent() async {
    final saved = await StorageService.getPin();
    if (!mounted) return;
    setState(() {
      if (saved == _currentPin) {
        _isVerifying = false;
      } else {
        _errorMessage = 'Incorrect PIN. Try again.';
      }
      _currentPin = '';
    });
  }

  void _onKeyTap(String digit) {
    setState(() {
      _errorMessage = '';
      if (_isVerifying) {
        if (_currentPin.length < 4) {
          _currentPin += digit;
          if (_currentPin.length == 4) {
            Future.delayed(const Duration(milliseconds: 200), _verifyCurrent);
          }
        }
      } else if (!_isConfirming) {
        if (_pin.length < 4) {
          _pin += digit;
          if (_pin.length == 4) {
            Future.delayed(const Duration(milliseconds: 300), () {
              setState(() => _isConfirming = true);
            });
          }
        }
      } else {
        if (_confirmPin.length < 4) {
          _confirmPin += digit;
          if (_confirmPin.length == 4) _validateAndSave();
        }
      }
    });
  }

  void _onDelete() {
    setState(() {
      _errorMessage = '';
      if (_isVerifying) {
        if (_currentPin.isNotEmpty) {
          _currentPin = _currentPin.substring(0, _currentPin.length - 1);
        }
      } else if (_isConfirming) {
        if (_confirmPin.isNotEmpty) {
          _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        }
      } else {
        if (_pin.isNotEmpty) {
          _pin = _pin.substring(0, _pin.length - 1);
        }
      }
    });
  }

  Future<void> _validateAndSave() async {
    if (_pin == _confirmPin) {
      await ref.read(authProvider.notifier).setupPin(_pin);
      if (!mounted) return;
      if (widget.isChange) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN changed')),
        );
        context.go(AppRoutes.settings);
      } else {
        context.go(AppRoutes.dashboard);
      }
    } else {
      setState(() {
        _errorMessage = 'PINs do not match. Try again.';
        _confirmPin = '';
        _pin = '';
        _isConfirming = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentPin =
        _isVerifying ? _currentPin : (_isConfirming ? _confirmPin : _pin);
    final title = _isVerifying
        ? 'Enter current PIN'
        : _isConfirming
            ? 'Confirm your PIN'
            : (widget.isChange ? 'Enter new PIN' : 'Create a PIN');
    final subtitle = _isVerifying
        ? "Verify it's you before changing your PIN"
        : _isConfirming
            ? 'Enter your PIN again to confirm'
            : 'This PIN secures your Tajirika data';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              if (widget.isChange)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.textSecondary,
                    onPressed: () => context.go(AppRoutes.settings),
                  ),
                )
              else
                const SizedBox(height: 48),
              const SizedBox(height: 8),

              // Icon
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.shadow,
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),

              const SizedBox(height: 32),

              Text(title, style: AppTextStyles.headingLarge),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: AppTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 52),

              // PIN dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < currentPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: filled ? 20 : 16,
                    height: filled ? 20 : 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? AppColors.pinFilled
                          : AppColors.pinEmpty,
                      boxShadow: filled
                          ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                              )
                            ]
                          : null,
                    ),
                  );
                }),
              ),

              const SizedBox(height: 16),

              if (_errorMessage.isNotEmpty)
                Text(
                  _errorMessage,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.error,
                  ),
                ),

              const Spacer(),

              PinKeypad(
                onKeyTap: _onKeyTap,
                onDelete: _onDelete,
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}