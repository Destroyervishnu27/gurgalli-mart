import 'address_model.dart';
import 'enums.dart';
import 'model_utils.dart';

class UserModel {
  const UserModel({
    required this.uid,
    required this.phone,
    this.name = '',
    required this.accountType,
    this.wholesaleApprovalStatus,
    this.businessName,
    this.gstin,
    this.businessAddress,
    this.businessDocUrl,
    this.rejectionReason,
    this.addresses = const [],
  });

  factory UserModel.fromMap(String uid, Map<String, dynamic> map) => UserModel(
    uid: uid,
    phone: map['phone'] as String? ?? '',
    name: map['name'] as String? ?? '',
    accountType: enumByName(
      AccountType.values,
      map['accountType'],
      AccountType.customer,
    ),
    wholesaleApprovalStatus: enumByNameOrNull(
      WholesaleApprovalStatus.values,
      map['wholesaleApprovalStatus'],
    ),
    businessName: map['businessName'] as String?,
    gstin: map['gstin'] as String?,
    businessAddress: map['businessAddress'] as String?,
    businessDocUrl: map['businessDocUrl'] as String?,
    rejectionReason: toStringMap(map['wholesaleReview'])['reason'] as String?,
    addresses: [
      for (final address in map['addresses'] as List? ?? const [])
        AddressModel.fromMap(toStringMap(address)),
    ],
  );

  final String uid;
  final String phone;
  final String name;
  final AccountType accountType;

  /// Null for retail customers.
  final WholesaleApprovalStatus? wholesaleApprovalStatus;

  // What a wholesaler submits for approval.
  final String? businessName;
  final String? gstin;
  final String? businessAddress;
  final String? businessDocUrl;

  /// Why the admin rejected the business documents, if they said. Written
  /// by the `approveWholesaler` function, so it is read here but never
  /// saved from an app.
  final String? rejectionReason;
  final List<AddressModel> addresses;

  /// Whether a wholesaler has sent in everything needed for review.
  bool get hasBusinessDetails =>
      (businessName ?? '').isNotEmpty &&
      (businessAddress ?? '').isNotEmpty &&
      (businessDocUrl ?? '').isNotEmpty;

  bool get isApprovedWholesaler =>
      accountType == AccountType.wholesaler &&
      wholesaleApprovalStatus == WholesaleApprovalStatus.approved;

  /// A copy with the given fields replaced.
  UserModel copyWith({
    String? name,
    WholesaleApprovalStatus? wholesaleApprovalStatus,
    String? businessName,
    String? gstin,
    String? businessAddress,
    String? businessDocUrl,
    List<AddressModel>? addresses,
  }) => UserModel(
    uid: uid,
    phone: phone,
    name: name ?? this.name,
    accountType: accountType,
    wholesaleApprovalStatus:
        wholesaleApprovalStatus ?? this.wholesaleApprovalStatus,
    businessName: businessName ?? this.businessName,
    gstin: gstin ?? this.gstin,
    businessAddress: businessAddress ?? this.businessAddress,
    businessDocUrl: businessDocUrl ?? this.businessDocUrl,
    rejectionReason: rejectionReason,
    addresses: addresses ?? this.addresses,
  );

  Map<String, dynamic> toMap() => {
    'phone': phone,
    'name': name,
    'accountType': accountType.name,
    'wholesaleApprovalStatus': wholesaleApprovalStatus?.name,
    'businessName': businessName,
    'gstin': gstin,
    'businessAddress': businessAddress,
    'businessDocUrl': businessDocUrl,
    'addresses': [for (final address in addresses) address.toMap()],
  };
}
