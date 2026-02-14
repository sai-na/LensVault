enum ReceiptCategory { groceries, dining, gas, medical, office, shopping, other }

class ReceiptItem {
  final String name;
  final double price;
  final int quantity;

  const ReceiptItem({
    required this.name,
    required this.price,
    this.quantity = 1,
  });

  double get total => price * quantity;

  ReceiptItem copyWith({String? name, double? price, int? quantity}) {
    return ReceiptItem(
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
    );
  }
}

class Receipt {
  final int? id;
  final int? scanId;
  final String storeName;
  final DateTime? date;
  final List<ReceiptItem> items;
  final double? subtotal;
  final double? tax;
  final double? total;
  final ReceiptCategory category;
  final String currency;

  const Receipt({
    this.id,
    this.scanId,
    required this.storeName,
    this.date,
    this.items = const [],
    this.subtotal,
    this.tax,
    this.total,
    this.category = ReceiptCategory.other,
    this.currency = '\$',
  });

  double get calculatedTotal =>
      total ?? items.fold(0.0, (sum, item) => sum + item.total);

  Receipt copyWith({
    int? id,
    int? scanId,
    String? storeName,
    DateTime? date,
    List<ReceiptItem>? items,
    double? subtotal,
    double? tax,
    double? total,
    ReceiptCategory? category,
    String? currency,
  }) {
    return Receipt(
      id: id ?? this.id,
      scanId: scanId ?? this.scanId,
      storeName: storeName ?? this.storeName,
      date: date ?? this.date,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      tax: tax ?? this.tax,
      total: total ?? this.total,
      category: category ?? this.category,
      currency: currency ?? this.currency,
    );
  }
}
