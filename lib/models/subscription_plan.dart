class SubscriptionPlan {
  final String id;
  final String libraryId;
  final String name;
  final double price;
  final int durationDays;
  final double discount;

  SubscriptionPlan({
    required this.id,
    required this.libraryId,
    required this.name,
    required this.price,
    required this.durationDays,
    this.discount = 0.0,
  });

  double get durationMonths => durationDays / 30.0;

  double getDynamicPrice(double baseMonthlyPrice) =>
      (baseMonthlyPrice * durationMonths - discount).clamp(0.0, double.infinity);

  double get effectivePrice => (price - discount).clamp(0.0, double.infinity);

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlan(
      id: json['id'] as String,
      libraryId: json['library_id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      durationDays: json['duration_days'] as int,
      discount: (json['discount'] as num? ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'library_id': libraryId,
      'name': name,
      'price': price,
      'duration_days': durationDays,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionPlan &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          libraryId == other.libraryId &&
          name == other.name &&
          price == other.price &&
          durationDays == other.durationDays &&
          discount == other.discount;

  @override
  int get hashCode =>
      id.hashCode ^
      libraryId.hashCode ^
      name.hashCode ^
      price.hashCode ^
      durationDays.hashCode ^
      discount.hashCode;
}
