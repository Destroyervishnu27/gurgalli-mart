import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// OTP verification (Requirements doc, wireframe 3). On success the session
/// changes and the router moves on; this screen never navigates forward
/// itself.
class OtpScreen extends ConsumerWidget {
  const OtpScreen({super.key, required this.request});

  final OtpRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OtpView(auth: ref.watch(authServiceProvider), request: request);
  }
}
