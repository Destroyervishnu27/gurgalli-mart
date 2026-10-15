import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../router.dart';

/// Login with a mobile number (Requirements doc, Delivery Boy wireframe 1).
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PhoneLoginView(
      auth: ref.watch(authServiceProvider),
      title: 'Gurgalli Partner',
      subtitle: 'Enter your mobile number to sign in and start delivering.',
      onCodeSent: (request) => context.push(Routes.otp, extra: request),
    );
  }
}

/// OTP verification. On success the session changes and the router moves
/// on.
class OtpScreen extends ConsumerWidget {
  const OtpScreen({super.key, required this.request});

  final OtpRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OtpView(auth: ref.watch(authServiceProvider), request: request);
  }
}
