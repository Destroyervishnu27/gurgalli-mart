import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../buyer_config.dart';
import '../../providers.dart';
import '../../router.dart';

/// Login with a mobile number (Requirements doc, wireframe 2). There is no
/// account-type choice: everyone who signs in gets this app's account type.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PhoneLoginView(
      auth: ref.watch(authServiceProvider),
      title: 'Welcome to Gurgalli Mart',
      subtitle: 'Enter your mobile number to sign in or create an account.',
      note: ref.watch(buyerConfigProvider).otherAppHint,
      onCodeSent: (request) => context.push(Routes.otp, extra: request),
    );
  }
}
