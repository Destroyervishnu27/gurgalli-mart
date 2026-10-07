/// Set once at sign-up by whichever app the user installed; never editable
/// afterwards.
enum AccountType { customer, wholesaler }

enum WholesaleApprovalStatus { pending, approved, rejected }

enum DiscountType { percent, fixed }

enum OrderStatus {
  placed,
  confirmed,
  packed,
  outForDelivery,
  delivered,
  cancelled,
  refunded,
}

enum FulfilmentType { homeDelivery, pickupPoint }

enum PaymentStatus { pending, success, failed, refunded }

enum PaymentMethod { upi, card, netBanking, wallet, cod }

enum KycStatus { pending, approved, rejected }

/// `assigned` is an offer the partner has not answered yet. A `rejected`
/// offer is finished: the order goes to another partner as a new delivery.
enum DeliveryStatus {
  assigned,
  accepted,
  pickedUp,
  delivered,
  rejected,
  cancelled,
}

enum WithdrawalStatus { requested, paid, rejected }
