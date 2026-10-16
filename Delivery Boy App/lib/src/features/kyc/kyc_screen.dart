import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// The vehicles a partner can deliver on, as stored and as shown.
const vehicleTypes = {
  'bike': 'Motorbike',
  'scooter': 'Scooter',
  'electric': 'Electric scooter',
  'bicycle': 'Bicycle',
};

/// KYC Registration (Requirements doc, section 7): identity proof, vehicle
/// documents, and bank details. A partner cannot go on duty until an admin
/// has reviewed what is sent from here.
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _vehicleNumberController;
  late final TextEditingController _holderController;
  late final TextEditingController _accountController;
  late final TextEditingController _ifscController;

  String? _vehicleType;
  PickedDocument? _idProof;
  PickedDocument? _vehicleDoc;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Filled in when the details are being sent again after a rejection.
    final partner = ref.read(sessionProvider).partner;
    _nameController = TextEditingController(text: partner?.name);
    _vehicleNumberController = TextEditingController(
      text: partner?.vehicleNumber,
    );
    _holderController = TextEditingController(
      text: partner?.bank?.accountHolder,
    );
    _accountController = TextEditingController(
      text: partner?.bank?.accountNumber,
    );
    _ifscController = TextEditingController(text: partner?.bank?.ifsc);
    _vehicleType = vehicleTypes.containsKey(partner?.vehicleType)
        ? partner?.vehicleType
        : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _vehicleNumberController.dispose();
    _holderController.dispose();
    _accountController.dispose();
    _ifscController.dispose();
    super.dispose();
  }

  /// A bicycle needs no licence or registration.
  bool get _needsVehicleDoc => _vehicleType != 'bicycle';

  static String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  static String? _validAccount(String? value) =>
      RegExp(r'^\d{9,18}$').hasMatch((value ?? '').trim())
      ? null
      : 'Enter the account number, 9 to 18 digits';

  static String? _validIfsc(String? value) =>
      RegExp(r'^[A-Za-z]{4}0[A-Za-z0-9]{6}$').hasMatch((value ?? '').trim())
      ? null
      : 'An IFSC looks like SBIN0001234';

  Future<void> _choose(ValueChanged<PickedDocument> onChosen) async {
    final document = await ref.read(documentPickerProvider)();
    if (document == null || !mounted) return;
    if (document.bytes.length > maxDocumentBytes) {
      setState(() => _error = 'That file is too large. The limit is 10 MB.');
      return;
    }
    setState(() {
      onChosen(document);
      _error = null;
    });
  }

  Future<String> _upload(String partnerId, PickedDocument document) => ref
      .read(storageServiceProvider)
      .uploadBytes(
        path: StorageService.partnerKycPath(partnerId, document.name),
        bytes: document.bytes,
        contentType: document.contentType,
      );

  Future<void> _submit() async {
    final session = ref.read(sessionProvider);
    final partner = session.partner;
    if (partner == null || !_formKey.currentState!.validate()) return;

    final savedIdProof = partner.idProofUrl ?? '';
    final savedVehicleDoc = partner.vehicleDocUrl ?? '';
    if (_idProof == null && savedIdProof.isEmpty) {
      setState(() => _error = 'Upload an identity proof so we can verify you.');
      return;
    }
    if (_needsVehicleDoc && _vehicleDoc == null && savedVehicleDoc.isEmpty) {
      setState(
        () => _error = 'Upload your driving licence or vehicle registration.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final idProof = _idProof;
      final vehicleDoc = _vehicleDoc;
      final idProofUrl = idProof == null
          ? savedIdProof
          : await _upload(partner.id, idProof);
      final vehicleDocUrl = vehicleDoc == null
          ? savedVehicleDoc
          : await _upload(partner.id, vehicleDoc);
      final vehicleNumber = _vehicleNumberController.text.trim().toUpperCase();
      await session.submitKyc(
        name: _nameController.text.trim(),
        vehicleType: _vehicleType!,
        vehicleNumber: vehicleNumber.isEmpty ? null : vehicleNumber,
        idProofUrl: idProofUrl,
        vehicleDocUrl: vehicleDocUrl.isEmpty ? null : vehicleDocUrl,
        bank: PartnerBankDetails(
          accountHolder: _holderController.text.trim(),
          accountNumber: _accountController.text.trim(),
          ifsc: _ifscController.text.trim().toUpperCase(),
        ),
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
    final partner = session.partner;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Register as a partner'),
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
            Text('About you', style: textTheme.titleMedium),
            const Divider(),
            TextFormField(
              controller: _nameController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: AppSpacing.md),
            _DocumentTile(
              title: 'Identity proof',
              hint: 'Aadhaar card, PAN card, or voter ID',
              chosen: _idProof?.name,
              onFile: (partner?.idProofUrl ?? '').isNotEmpty,
              onTap: _submitting
                  ? null
                  : () => _choose((document) => _idProof = document),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Your vehicle', style: textTheme.titleMedium),
            const Divider(),
            DropdownButtonFormField<String>(
              initialValue: _vehicleType,
              validator: (value) => value == null ? 'Required' : null,
              decoration: const InputDecoration(labelText: 'Vehicle Type'),
              items: [
                for (final entry in vehicleTypes.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _vehicleType = value),
            ),
            if (_needsVehicleDoc) ...[
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _vehicleNumberController,
                enabled: !_submitting,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Number',
                  hintText: 'RJ14 AB 1234',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _DocumentTile(
                title: 'Vehicle document',
                hint: 'Driving licence or registration certificate',
                chosen: _vehicleDoc?.name,
                onFile: (partner?.vehicleDocUrl ?? '').isNotEmpty,
                onTap: _submitting
                    ? null
                    : () => _choose((document) => _vehicleDoc = document),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text('Bank account for payouts', style: textTheme.titleMedium),
            const Divider(),
            TextFormField(
              controller: _holderController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: _required,
              decoration: const InputDecoration(
                labelText: 'Account Holder Name',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _accountController,
              enabled: !_submitting,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(18),
              ],
              validator: _validAccount,
              decoration: const InputDecoration(labelText: 'Account Number'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _ifscController,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(11)],
              validator: _validIfsc,
              decoration: const InputDecoration(labelText: 'IFSC Code'),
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

/// A tappable box for choosing one document: a photo or a PDF.
class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.title,
    required this.hint,
    required this.chosen,
    required this.onFile,
    required this.onTap,
  });

  final String title;
  final String hint;

  /// The name of the file just chosen, if any.
  final String? chosen;

  /// Whether a document was already sent in earlier.
  final bool onFile;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final done = chosen != null || onFile;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(
              done ? Icons.task_outlined : Icons.upload_file_outlined,
              size: 32,
              color: context.brand.primary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    chosen ??
                        (onFile
                            ? 'Document on file. Tap to replace it.'
                            : hint),
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
