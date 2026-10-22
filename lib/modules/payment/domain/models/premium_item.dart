import 'dart:convert';

import 'package:fitplayer_flutter/modules/payment/domain/services/map_value_parser.dart';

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

  /// Последний резерв, если Firestore и API не отдали тарифы.
  /// id — реальные документы коллекции Subscriptions.
  static List<PremiumItem> fallbackCatalog() => [
        PremiumItem(
          id: 'NsycKuSZi0R1AkofknST',
          name: '1 Месяц',
          amount: 30000,
          durationDays: 30,
        ),
        PremiumItem(
          id: 'RpHtgkeECgUdDz3nvx7q',
          name: '3 Месяца',
          amount: 79900,
          durationDays: 90,
        ),
        PremiumItem(
          id: 'HrcmldkLFY0MckNfaLUp',
          name: '1 Год',
          amount: 299900,
          durationDays: 365,
        ),
      ];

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

  factory PremiumItem.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    return PremiumItem(
      id: MapValueParser.toText(map['id'], documentId ?? ''),
      name: MapValueParser.toText(map['name']),
      amount: MapValueParser.toInt(map['amount']),
      durationDays: MapValueParser.toInt(map['durationDays']),
    );
  }

  /// Один битый документ не должен ронять весь каталог.
  static PremiumItem? tryFromMap(
    Map<String, dynamic>? map, {
    String? documentId,
  }) {
    if (map == null) return null;
    try {
      final item = PremiumItem.fromMap(map, documentId: documentId);
      if (item.id.isEmpty || item.amount <= 0 || item.durationDays <= 0) {
        return null;
      }
      return item;
    } catch (_) {
      return null;
    }
  }

  static List<PremiumItem> parseList(
    Iterable<dynamic> raw, {
    String Function(Map<String, dynamic> map, int index)? documentIdOf,
  }) {
    final items = <PremiumItem>[];
    var index = 0;
    for (final entry in raw) {
      if (entry is! Map) {
        index++;
        continue;
      }
      final map = Map<String, dynamic>.from(entry);
      final documentId = documentIdOf?.call(map, index);
      final item = tryFromMap(map, documentId: documentId);
      if (item != null) items.add(item);
      index++;
    }
    return items;
  }

  static List<PremiumItem> parsePlansResponse(dynamic decoded) {
    if (decoded is! Map) return const [];
    final items = decoded['items'];
    if (items is! List) return const [];
    return parseList(items);
  }

  factory PremiumItem.fromJson(String source) =>
      PremiumItem.fromMap(json.decode(source) as Map<String, dynamic>);

  String toJson() => json.encode(toMap());

  @override
  String toString() {
    return 'PremiumItem(id: $id, name: $name, amount: $amount, durationDays: $durationDays)';
  }

  @override
  bool operator ==(covariant PremiumItem other) {
    if (identical(this, other)) return true;

    return other.id == id &&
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
