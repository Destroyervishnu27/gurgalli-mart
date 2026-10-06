import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../providers.dart';
import 'auth_errors.dart';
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

/// OTP verification (Requirements doc, wireframe 3). On success the session
/// changes and the router moves on; this screen never navigates forward
/// itself.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.request});

  final OtpRequest request;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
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
      await ref
          .read(authServiceProvider)
          .verifyOtp(verificationId: _verificationId, smsCode: _code);
      // Signed in: the router takes over from here.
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
      await ref
          .read(authServiceProvider)
          .sendOtp(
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
