import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../widgets/dark_status_bar.dart';

import '../../buyer_config.dart';
import '../../providers.dart';
import '../../router.dart';
import '../../widgets/brand_logo.dart';
import 'auth_errors.dart';
import 'otp_screen.dart';

/// Login with a mobile number (Requirements doc, wireframe 2). There is no
/// account-type choice: everyone who signs in gets this app's account type.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phoneNumber = AuthService.toIndianE164(_phoneController.text);
    if (phoneNumber == null) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });

    void fail(Object error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = authErrorMessage(error);
      });
    }

    try {
      await ref
          .read(authServiceProvider)
          .sendOtp(
            phoneNumber: phoneNumber,
            onFailed: fail,
            onCodeSent: (verificationId, resendToken) {
              if (!mounted) return;
              setState(() => _sending = false);
              context.push(
                Routes.otp,
                extra: OtpRequest(
                  phoneNumber: phoneNumber,
                  verificationId: verificationId,
                  resendToken: resendToken,
                ),
              );
            },
          );
    } catch (error) {
      fail(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DarkStatusBar(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.lg),
                const BrandLogo(size: 64),
                const SizedBox(height: AppSpacing.lg),
                Text('Welcome to The Mart', style: textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Enter your mobile number to sign in or create an account.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  enabled: !_sending,
                  onSubmitted: (_) => _sendCode(),
                  style: textTheme.titleMedium,
                  decoration: InputDecoration(
                    prefixText: '+91  ',
                    hintText: 'Enter mobile number',
                    errorText: _error,
                    errorMaxLines: 2,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Continue',
                  expand: true,
                  isLoading: _sending,
                  onPressed: _sendCode,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'We will send a 6-digit code by SMS to verify your number.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Text(
                    ref.watch(buyerConfigProvider).otherAppHint,
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
