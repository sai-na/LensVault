enum PurchaseTier { free, premium, pro, lifetime }

class Entitlement {
  final PurchaseTier tier;
  final String? productId;
  final DateTime? expiryDate;
  final bool maybeExpired;

  const Entitlement({
    this.tier = PurchaseTier.free,
    this.productId,
    this.expiryDate,
    this.maybeExpired = false,
  });

  bool get isActive =>
      tier == PurchaseTier.lifetime ||
      (tier != PurchaseTier.free &&
          expiryDate != null &&
          expiryDate!.isAfter(DateTime.now()));
}
