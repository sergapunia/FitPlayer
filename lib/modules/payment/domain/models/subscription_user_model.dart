// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

import 'package:fitplayer_flutter/modules/payment/domain/services/map_value_parser.dart';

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

  factory SubscriptionUserModel.fromMap(Map<String, dynamic> map) {
    return SubscriptionUserModel(
      idSubscription: MapValueParser.toText(map['idSubscription']),
      idUser: MapValueParser.toText(map['idUser']),
      paymentId: MapValueParser.toText(map['paymentId']),
      dateStart: MapValueParser.toEpochMs(map['dateStart']) ??
          MapValueParser.toInt(map['dateStart']),
      dateEnd: MapValueParser.toEpochMs(map['dateEnd']) ??
          MapValueParser.toInt(map['dateEnd']),
      amount: MapValueParser.toInt(map['amount']),
      name: MapValueParser.toText(map['name']),
      durationDays: MapValueParser.toInt(map['durationDays']),
      isActive: MapValueParser.toBool(map['isActive'], true),
      autoRenew: MapValueParser.toBool(map['autoRenew'], true),
      rebillId: MapValueParser.toText(map['rebillId']),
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
