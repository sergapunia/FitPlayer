import 'dart:convert';
class PremiumItem {
  final String id;
  final String name;
  final int amount;
  final int durationDays;
  PremiumItem({
    required this.id,
    required this.name,
    required this.amount,
    required this.durationDays,
  });


  PremiumItem copyWith({
    String? id,
    String? name,
    int? amount,
    int? durationDays,
  }) {
    return PremiumItem(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      durationDays: durationDays ?? this.durationDays,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'amount': amount,
      'durationDays': durationDays,
    };
  }

  factory PremiumItem.fromMap(Map<String, dynamic> map) {
    return PremiumItem(
      id: map['id'] as String,
      name: map['name'] as String,
      amount: map['amount'] as int,
      durationDays: map['durationDays'] as int,
    );
  }

  String toJson() => json.encode(toMap());

  factory PremiumItem.fromJson(String source) => PremiumItem.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'PremiumItem(id: $id, name: $name, amount: $amount, durationDays: $durationDays)';
  }

  @override
  bool operator ==(covariant PremiumItem other) {
    if (identical(this, other)) return true;
  
    return 
      other.id == id &&
      other.name == name &&
      other.amount == amount &&
      other.durationDays == durationDays;
  }

  @override
  int get hashCode {
    return id.hashCode ^
      name.hashCode ^
      amount.hashCode ^
      durationDays.hashCode;
  }
}
