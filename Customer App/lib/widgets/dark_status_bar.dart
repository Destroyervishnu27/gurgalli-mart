import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Gives a light-coloured screen with no app bar dark status bar icons.
/// Without it the clock and battery are drawn white on white.
class DarkStatusBar extends StatelessWidget {
  const DarkStatusBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: child,
    );
  }
}
