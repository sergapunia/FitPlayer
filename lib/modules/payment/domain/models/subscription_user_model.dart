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
  SubscriptionUserModel({
    required this.idSubscription,
    required this.idUser,
    required this.paymentId,
    required this.dateStart,
    required this.dateEnd,
    required this.amount,
    required this.name,
  });
  

  SubscriptionUserModel copyWith({
    String? idSubscription,
    String? idUser,
    String? paymentId,
    int? dateStart,
    int? dateEnd,
    int? amount,
    String? name,
  }) {
    return SubscriptionUserModel(
      idSubscription: idSubscription ?? this.idSubscription,
      idUser: idUser ?? this.idUser,
      paymentId: paymentId ?? this.paymentId,
      dateStart: dateStart ?? this.dateStart,
      dateEnd: dateEnd ?? this.dateEnd,
      amount: amount ?? this.amount,
      name: name ?? this.name,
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
    };
  }

  factory SubscriptionUserModel.fromMap(Map<String, dynamic> map) {
    return SubscriptionUserModel(
      idSubscription: map['idSubscription'] as String,
      idUser: map['idUser'] as String,
      paymentId: map['paymentId'] as String,
      dateStart: map['dateStart'] as int,
      dateEnd: map['dateEnd'] as int,
      amount: map['amount'] as int,
      name: map['name'] as String,
    );
  }

  String toJson() => json.encode(toMap());

  factory SubscriptionUserModel.fromJson(String source) => SubscriptionUserModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'SubscriptionUserModel(idSubscription: $idSubscription, idUser: $idUser, paymentId: $paymentId, dateStart: $dateStart, dateEnd: $dateEnd, amount: $amount, name: $name)';
  }

  @override
  bool operator ==(covariant SubscriptionUserModel other) {
    if (identical(this, other)) return true;
  
    return 
      other.idSubscription == idSubscription &&
      other.idUser == idUser &&
      other.paymentId == paymentId &&
      other.dateStart == dateStart &&
      other.dateEnd == dateEnd &&
      other.amount == amount &&
      other.name == name;
  }

  @override
  int get hashCode {
    return idSubscription.hashCode ^
      idUser.hashCode ^
      paymentId.hashCode ^
      dateStart.hashCode ^
      dateEnd.hashCode ^
      amount.hashCode ^
      name.hashCode;
  }
}
