// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

class SubscriptionUserModel {
  final String idSubscription;
  final String idUser;
  final String paymentId;
  final int dateStart;
  final int dateEnd;
  final int amount;
  final String name;
  final int durationDays;
  final bool isActive;
  final bool autoRenew;
  final String rebillId;

  SubscriptionUserModel({
    required this.idSubscription,
    required this.idUser,
    required this.paymentId,
    required this.dateStart,
    required this.dateEnd,
    required this.amount,
    required this.name,
    this.durationDays = 0,
    this.isActive = true,
    this.autoRenew = true,
    this.rebillId = '',
  });

  SubscriptionUserModel copyWith({
    String? idSubscription,
    String? idUser,
    String? paymentId,
    int? dateStart,
    int? dateEnd,
    int? amount,
    String? name,
    int? durationDays,
    bool? isActive,
    bool? autoRenew,
    String? rebillId,
  }) {
    return SubscriptionUserModel(
      idSubscription: idSubscription ?? this.idSubscription,
      idUser: idUser ?? this.idUser,
      paymentId: paymentId ?? this.paymentId,
      dateStart: dateStart ?? this.dateStart,
      dateEnd: dateEnd ?? this.dateEnd,
      amount: amount ?? this.amount,
      name: name ?? this.name,
      durationDays: durationDays ?? this.durationDays,
      isActive: isActive ?? this.isActive,
      autoRenew: autoRenew ?? this.autoRenew,
      rebillId: rebillId ?? this.rebillId,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'idSubscription': idSubscription,
      'idUser': idUser,
      'paymentId': paymentId,
      'dateStart': dateStart,
      'dateEnd': dateEnd,
      'amount': amount,
      'name': name,
      'durationDays': durationDays,
      'isActive': isActive,
      'autoRenew': autoRenew,
      'rebillId': rebillId,
    };
  }

  static int _asInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static String _asString(dynamic value, [String fallback = '']) {
    if (value == null) return fallback;
    return value.toString();
  }

  static bool _asBool(dynamic value, [bool fallback = true]) {
    if (value is bool) return value;
    if (value == null) return fallback;
    return value.toString().toLowerCase() != 'false';
  }

  factory SubscriptionUserModel.fromMap(Map<String, dynamic> map) {
    return SubscriptionUserModel(
      idSubscription: _asString(map['idSubscription']),
      idUser: _asString(map['idUser']),
      paymentId: _asString(map['paymentId']),
      dateStart: _asInt(map['dateStart']),
      dateEnd: _asInt(map['dateEnd']),
      amount: _asInt(map['amount']),
      name: _asString(map['name']),
      durationDays: _asInt(map['durationDays']),
      isActive: _asBool(map['isActive'], true),
      autoRenew: _asBool(map['autoRenew'], true),
      rebillId: _asString(map['rebillId']),
    );
  }

  String toJson() => json.encode(toMap());

  factory SubscriptionUserModel.fromJson(String source) =>
      SubscriptionUserModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'SubscriptionUserModel(idSubscription: $idSubscription, idUser: $idUser, paymentId: $paymentId, dateStart: $dateStart, dateEnd: $dateEnd, amount: $amount, name: $name, durationDays: $durationDays, isActive: $isActive, autoRenew: $autoRenew)';
  }

  @override
  bool operator ==(covariant SubscriptionUserModel other) {
    if (identical(this, other)) return true;

    return other.idSubscription == idSubscription &&
        other.idUser == idUser &&
        other.paymentId == paymentId &&
        other.dateStart == dateStart &&
        other.dateEnd == dateEnd &&
        other.amount == amount &&
        other.name == name &&
        other.durationDays == durationDays &&
        other.isActive == isActive &&
        other.autoRenew == autoRenew &&
        other.rebillId == rebillId;
  }

  @override
  int get hashCode {
    return idSubscription.hashCode ^
        idUser.hashCode ^
        paymentId.hashCode ^
        dateStart.hashCode ^
        dateEnd.hashCode ^
        amount.hashCode ^
        name.hashCode ^
        durationDays.hashCode ^
        isActive.hashCode ^
        autoRenew.hashCode ^
        rebillId.hashCode;
  }
}
