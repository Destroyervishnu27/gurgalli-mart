import 'enums.dart';
import 'model_utils.dart';

/// A delivery partner's request to be paid some of their earnings:
/// `withdrawals/{id}`, created by the `requestWithdrawal` Cloud Function
/// and settled by an admin.
class WithdrawalModel {
  const WithdrawalModel({
    required this.id,
    required this.partnerId,
    required this.amount,
    this.status = WithdrawalStatus.requested,
    this.createdAt,
  });

  factory WithdrawalModel.fromMap(String id, Map<String, dynamic> map) =>
      WithdrawalModel(
        id: id,
        partnerId: map['partnerId'] as String? ?? '',
        amount: toDouble(map['amount']),
        status: enumByName(
          WithdrawalStatus.values,
          map['status'],
          WithdrawalStatus.requested,
        ),
        createdAt: toDateTime(map['createdAt']),
      );

  final String id;
  final String partnerId;
  final double amount;
  final WithdrawalStatus status;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() => {
    'partnerId': partnerId,
    'amount': amount,
    'status': status.name,
    'createdAt': toTimestamp(createdAt),
  };
}
