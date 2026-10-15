import 'enums.dart';
import 'model_utils.dart';

class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.orderId,
    required this.provider,
    this.status = PaymentStatus.pending,
    required this.method,
    required this.amount,
  });

  factory PaymentModel.fromMap(String id, Map<String, dynamic> map) =>
      PaymentModel(
        id: id,
        orderId: map['orderId'] as String? ?? '',
        provider: map['provider'] as String? ?? '',
        status: enumByName(
          PaymentStatus.values,
          map['status'],
          PaymentStatus.pending,
        ),
        method: enumByName(
          PaymentMethod.values,
          map['method'],
          PaymentMethod.cod,
        ),
        amount: toDouble(map['amount']),
      );

  final String id;
  final String orderId;

  /// Payment gateway name, e.g. "razorpay"; "cod" for Cash on Delivery.
  final String provider;
  final PaymentStatus status;
  final PaymentMethod method;
  final double amount;

  Map<String, dynamic> toMap() => {
    'orderId': orderId,
    'provider': provider,
    'status': status.name,
    'method': method.name,
    'amount': amount,
  };
}
