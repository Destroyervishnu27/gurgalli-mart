import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// Rate Order: one to five stars and an optional comment, once per
/// delivered order.
Future<void> showRateOrderSheet(
  BuildContext context, {
  required String orderId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (context) => _RateOrderSheet(orderId: orderId),
  );
}

class _RateOrderSheet extends ConsumerStatefulWidget {
  const _RateOrderSheet({required this.orderId});

  final String orderId;

  @override
  ConsumerState<_RateOrderSheet> createState() => _RateOrderSheetState();
}

class _RateOrderSheetState extends ConsumerState<_RateOrderSheet> {
  final _commentController = TextEditingController();
  int _stars = 0;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(orderRepositoryProvider)
          .rate(
            widget.orderId,
            stars: _stars,
            comment: _commentController.text.trim(),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'We could not save your rating. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('How was your order?', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    iconSize: 36,
                    tooltip: '$star ${star == 1 ? 'star' : 'stars'}',
                    color: AppColors.accent,
                    icon: Icon(star <= _stars ? Icons.star : Icons.star_border),
                    onPressed: _saving
                        ? null
                        : () => setState(() => _stars = star),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _commentController,
              enabled: !_saving,
              maxLength: 500,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Tell us more (optional)',
                errorText: _error,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Submit rating',
              expand: true,
              isLoading: _saving,
              onPressed: _stars == 0 ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
