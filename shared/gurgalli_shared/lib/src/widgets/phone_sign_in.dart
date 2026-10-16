import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../theme/brand_colors.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/auth_errors.dart';
import 'app_button.dart';
import 'brand_logo.dart';
import 'dark_status_bar.dart';
import 'otp_input.dart';

/// What the OTP screen needs from the login screen.
class OtpRequest {
  const OtpRequest({
    required this.phoneNumber,
    required this.verificationId,
    this.resendToken,
  });

  final String phoneNumber;
  final String verificationId;
  final int? resendToken;
}

/// Login with a mobile number, the first screen of every app that signs in
/// by phone. It sends the code and reports [onCodeSent]; the app decides
/// where to go next.
class PhoneLoginView extends StatefulWidget {
  const PhoneLoginView({
    super.key,
    required this.auth,
    required this.title,
    required this.subtitle,
    required this.onCodeSent,
    this.note,
  });

  final AuthService auth;
  final String title;
  final String subtitle;
  final ValueChanged<OtpRequest> onCodeSent;

  /// An optional highlighted line under the form.
  final String? note;

  @override
  State<PhoneLoginView> createState() => _PhoneLoginViewState();
}

class _PhoneLoginViewState extends State<PhoneLoginView> {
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
      await widget.auth.sendOtp(
        phoneNumber: phoneNumber,
        onFailed: fail,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() => _sending = false);
          widget.onCodeSent(
            OtpRequest(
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
    final note = widget.note;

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
                Text(widget.title, style: textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  widget.subtitle,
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
                if (note != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: context.brand.light,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Text(note, style: textTheme.titleSmall),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// OTP verification. On success the user is signed in and the app's session
/// moves on; this screen never navigates forward itself.
class OtpView extends StatefulWidget {
  const OtpView({super.key, required this.auth, required this.request});

  final AuthService auth;
  final OtpRequest request;

  @override
  State<OtpView> createState() => _OtpViewState();
}

class _OtpViewState extends State<OtpView> {
  static const _resendDelaySeconds = 30;

  late String _verificationId = widget.request.verificationId;
  late int? _resendToken = widget.request.resendToken;
  String _code = '';
  bool _verifying = false;
  bool _resending = false;
  String? _error;
  int _secondsUntilResend = _resendDelaySeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startResendCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startResendCountdown() {
    _timer?.cancel();
    _secondsUntilResend = _resendDelaySeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsUntilResend--);
      if (_secondsUntilResend <= 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    if (_code.length != 6 || _verifying) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await widget.auth.verifyOtp(
        verificationId: _verificationId,
        smsCode: _code,
      );
      // Signed in: the app's session takes over from here.
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = authErrorMessage(error);
      });
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
    });

    void fail(Object error) {
      if (!mounted) return;
      setState(() {
        _resending = false;
        _error = authErrorMessage(error);
      });
    }

    try {
      await widget.auth.sendOtp(
        phoneNumber: widget.request.phoneNumber,
        resendToken: _resendToken,
        onFailed: fail,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _resending = false;
            _startResendCountdown();
          });
        },
      );
    } catch (error) {
      fail(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Verify your number', style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Enter the 6-digit code sent to ${widget.request.phoneNumber}.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              OtpInput(
                enabled: !_verifying,
                onChanged: (code) => setState(() {
                  _code = code;
                  _error = null;
                }),
                onCompleted: (_) => _verify(),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_error != null)
                Text(
                  _error!,
                  style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                )
              else if (_secondsUntilResend > 0)
                Text(
                  'Resend code in $_secondsUntilResend s',
                  style: textTheme.bodySmall,
                ),
              if (_secondsUntilResend <= 0)
                AppButton(
                  label: 'Resend code',
                  variant: AppButtonVariant.text,
                  isLoading: _resending,
                  onPressed: _resend,
                ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Verify & Continue',
                expand: true,
                isLoading: _verifying,
                onPressed: _code.length == 6 ? _verify : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
