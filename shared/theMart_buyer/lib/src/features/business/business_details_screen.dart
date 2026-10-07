import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../business/document_picker.dart';
import '../../providers.dart';

/// Business Details & Document Upload (Requirements doc, Wholesaler
/// wireframe 4). A wholesaler cannot see prices or order until an admin has
/// reviewed what is sent from here.
class BusinessDetailsScreen extends ConsumerStatefulWidget {
  const BusinessDetailsScreen({super.key});

  @override
  ConsumerState<BusinessDetailsScreen> createState() =>
      _BusinessDetailsScreenState();
}

class _BusinessDetailsScreenState extends ConsumerState<BusinessDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _gstinController;
  late final TextEditingController _addressController;

  PickedDocument? _document;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Filled in when the details are being sent again after a rejection.
    final user = ref.read(sessionProvider).user;
    _nameController = TextEditingController(text: user?.businessName);
    _gstinController = TextEditingController(text: user?.gstin);
    _addressController = TextEditingController(text: user?.businessAddress);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _gstinController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  static String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  /// A GSTIN is optional, but if one is typed it must be 15 letters and
  /// digits.
  static String? _validGstin(String? value) {
    final gstin = (value ?? '').trim();
    if (gstin.isEmpty) return null;
    return RegExp(r'^[0-9A-Za-z]{15}$').hasMatch(gstin)
        ? null
        : 'A GSTIN has 15 letters and digits';
  }

  Future<void> _chooseDocument() async {
    final document = await ref.read(documentPickerProvider)();
    if (document == null || !mounted) return;
    if (document.bytes.length > maxDocumentBytes) {
      setState(() => _error = 'That file is too large. The limit is 10 MB.');
      return;
    }
    setState(() {
      _document = document;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final session = ref.read(sessionProvider);
    final user = session.user;
    if (user == null || !_formKey.currentState!.validate()) return;

    final document = _document;
    final existingUrl = user.businessDocUrl ?? '';
    if (document == null && existingUrl.isEmpty) {
      setState(() => _error = 'Upload a document so we can verify you.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final documentUrl = document == null
          ? existingUrl
          : await ref
                .read(storageServiceProvider)
                .uploadBytes(
                  path: StorageService.businessDocPath(user.uid, document.name),
                  bytes: document.bytes,
                  contentType: document.contentType,
                );
      final gstin = _gstinController.text.trim().toUpperCase();
      await session.submitBusinessDetails(
        businessName: _nameController.text.trim(),
        gstin: gstin.isEmpty ? null : gstin,
        businessAddress: _addressController.text.trim(),
        businessDocUrl: documentUrl,
      );
      // The session moves to "under review" and the router follows.
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'We could not send your details. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final hasSavedDocument = (session.user?.businessDocUrl ?? '').isNotEmpty;
    final document = _document;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tell us about your business'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: _submitting ? null : session.signOut,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextFormField(
              controller: _nameController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: _required,
              decoration: const InputDecoration(
                labelText: 'Business / Shop Name',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _gstinController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: _validGstin,
              decoration: const InputDecoration(labelText: 'GSTIN (optional)'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _addressController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.words,
              maxLines: 2,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Business Address'),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Upload Document', style: textTheme.titleMedium),
            const Divider(),
            InkWell(
              onTap: _submitting ? null : _chooseDocument,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Icon(
                      document != null || hasSavedDocument
                          ? Icons.task_outlined
                          : Icons.upload_file_outlined,
                      size: 40,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      document?.name ??
                          (hasSavedDocument
                              ? 'Document on file. Tap to replace it.'
                              : 'Shop license / GST certificate / ID proof'),
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'A photo or a PDF, up to 10 MB',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(color: AppColors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Submit for Approval',
              expand: true,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
