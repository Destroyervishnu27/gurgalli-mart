import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'model_utils.dart';

/// Where a delivery partner's earnings are paid.
class PartnerBankDetails {
  const PartnerBankDetails({
    required this.accountHolder,
    required this.accountNumber,
    required this.ifsc,
  });

  /// Reads stored bank details, or returns null if there are none.
  static PartnerBankDetails? fromMap(Object? value) {
    if (value is! Map) return null;
    final map = toStringMap(value);
    return PartnerBankDetails(
      accountHolder: map['accountHolder'] as String? ?? '',
      accountNumber: map['accountNumber'] as String? ?? '',
      ifsc: map['ifsc'] as String? ?? '',
    );
  }

  final String accountHolder;
  final String accountNumber;
  final String ifsc;

  bool get isComplete =>
      accountHolder.isNotEmpty && accountNumber.isNotEmpty && ifsc.isNotEmpty;

  /// The account number with all but its last four digits hidden.
  String get maskedAccountNumber {
    if (accountNumber.length <= 4) return accountNumber;
    final shown = accountNumber.substring(accountNumber.length - 4);
    return '${'•' * (accountNumber.length - 4)}$shown';
  }

  Map<String, dynamic> toMap() => {
    'accountHolder': accountHolder,
    'accountNumber': accountNumber,
    'ifsc': ifsc,
  };
}

/// A delivery partner: `deliveryPartners/{uid}`.
///
/// The partner's app writes the profile and KYC fields. The duty flag, the
/// earnings fields, and the KYC decision are written only by the backend.
class DeliveryPartnerModel {
  const DeliveryPartnerModel({
    required this.id,
    required this.name,
    required this.phone,
    this.kycStatus = KycStatus.pending,
    this.rejectionReason,
    this.vehicleType,
    this.vehicleNumber,
    this.idProofUrl,
    this.vehicleDocUrl,
    this.bank,
    this.isOnline = false,
    this.currentLocation,
    this.activeDeliveryId,
    this.balance = 0,
    this.cashInHand = 0,
    this.deliveredCount = 0,
  });

  factory DeliveryPartnerModel.fromMap(String id, Map<String, dynamic> map) {
    final docs = toStringMap(map['kycDocs']);
    return DeliveryPartnerModel(
      id: id,
      name: map['name'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      kycStatus: enumByName(
        KycStatus.values,
        map['kycStatus'],
        KycStatus.pending,
      ),
      rejectionReason: map['rejectionReason'] as String?,
      vehicleType: map['vehicleType'] as String?,
      vehicleNumber: map['vehicleNumber'] as String?,
      idProofUrl: docs['idProofUrl'] as String?,
      vehicleDocUrl: docs['vehicleDocUrl'] as String?,
      bank: PartnerBankDetails.fromMap(map['bank']),
      isOnline: map['isOnline'] as bool? ?? false,
      currentLocation: map['currentLocation'] as GeoPoint?,
      activeDeliveryId: map['activeDeliveryId'] as String?,
      balance: toDouble(map['balance']),
      cashInHand: toDouble(map['cashInHand']),
      deliveredCount: toInt(map['deliveredCount']),
    );
  }

  final String id;
  final String name;
  final String phone;
  final KycStatus kycStatus;

  /// Why an admin rejected the documents, if they did.
  final String? rejectionReason;

  /// e.g. "bike", "scooter", "bicycle".
  final String? vehicleType;
  final String? vehicleNumber;

  /// Uploaded KYC documents: an identity proof, and the driving licence or
  /// vehicle registration.
  final String? idProofUrl;
  final String? vehicleDocUrl;
  final PartnerBankDetails? bank;

  /// The duty toggle. Orders are only offered to partners who are online.
  final bool isOnline;
  final GeoPoint? currentLocation;

  /// The delivery the partner is holding, offered or accepted; one at a
  /// time.
  final String? activeDeliveryId;

  /// Earnings not yet withdrawn, in rupees.
  final double balance;

  /// Cash collected from buyers and not yet handed in to the store.
  final double cashInHand;
  final int deliveredCount;

  /// Whether everything an admin needs to review has been sent in.
  bool get hasKycDetails =>
      name.isNotEmpty &&
      (vehicleType ?? '').isNotEmpty &&
      (idProofUrl ?? '').isNotEmpty &&
      (bank?.isComplete ?? false);

  bool get isApproved => kycStatus == KycStatus.approved;

  /// A copy with the given profile fields replaced.
  DeliveryPartnerModel copyWith({
    String? name,
    KycStatus? kycStatus,
    String? vehicleType,
    String? vehicleNumber,
    String? idProofUrl,
    String? vehicleDocUrl,
    PartnerBankDetails? bank,
    bool? isOnline,
  }) => DeliveryPartnerModel(
    id: id,
    name: name ?? this.name,
    phone: phone,
    kycStatus: kycStatus ?? this.kycStatus,
    rejectionReason: rejectionReason,
    vehicleType: vehicleType ?? this.vehicleType,
    vehicleNumber: vehicleNumber ?? this.vehicleNumber,
    idProofUrl: idProofUrl ?? this.idProofUrl,
    vehicleDocUrl: vehicleDocUrl ?? this.vehicleDocUrl,
    bank: bank ?? this.bank,
    isOnline: isOnline ?? this.isOnline,
    currentLocation: currentLocation,
    activeDeliveryId: activeDeliveryId,
    balance: balance,
    cashInHand: cashInHand,
    deliveredCount: deliveredCount,
  );

  /// The fields a partner's own app may write. The backend's fields
  /// (duty, earnings, the active delivery) are deliberately left out.
  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'kycStatus': kycStatus.name,
    'vehicleType': vehicleType,
    'vehicleNumber': vehicleNumber,
    'kycDocs': {'idProofUrl': idProofUrl, 'vehicleDocUrl': vehicleDocUrl},
    'bank': bank?.toMap(),
  };
}
