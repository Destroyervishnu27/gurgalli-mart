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
    this.businessDocUrl,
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
    businessDocUrl: map['businessDocUrl'] as String?,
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
  final String? businessDocUrl;
  final List<AddressModel> addresses;

  bool get isApprovedWholesaler =>
      accountType == AccountType.wholesaler &&
      wholesaleApprovalStatus == WholesaleApprovalStatus.approved;

  Map<String, dynamic> toMap() => {
    'phone': phone,
    'name': name,
    'accountType': accountType.name,
    'wholesaleApprovalStatus': wholesaleApprovalStatus?.name,
    'businessDocUrl': businessDocUrl,
    'addresses': [for (final address in addresses) address.toMap()],
  };
}
