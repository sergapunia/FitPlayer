import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';

class UserModel {
  final String email;
  final Timestamp? createDate;
  final SubscriptionUserModel? subscription;
  UserModel({
    required this.email,
     this.createDate,
    required this.subscription,
  });

  UserModel copyWith({
    String? email,
    Timestamp? createDate,
    SubscriptionUserModel? subscription,
  }) {
    return UserModel(
      email: email ?? this.email,
      createDate: createDate ?? this.createDate,
      subscription: subscription ?? this.subscription,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'email': email,
      'createDate': createDate,
      "subscription": subscription?.toMap(),
    };
  }

  Map<String,dynamic> toShared(){
     return <String, dynamic>{
      'email': email,
      'createDate': createDate?.millisecondsSinceEpoch,
      "subscription": subscription?.toMap(),
    };
  }

  factory UserModel.fromShared(Map<String,dynamic> map){
return UserModel(
      email: map['email'] ?? "",
      createDate: map['createDate']!=null?Timestamp.fromMillisecondsSinceEpoch(map["createDate"]):null,
      subscription: map['subscription'] != null
        ? SubscriptionUserModel.fromMap(Map<String, dynamic>.from(map['subscription']))
        : null,
    );
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final rawSub = map['subscription'];
    SubscriptionUserModel? subscription;
    if (rawSub is Map<String, dynamic>) {
      subscription = SubscriptionUserModel.fromMap(rawSub);
    } else if (rawSub is Map) {
      subscription = SubscriptionUserModel.fromMap(
        Map<String, dynamic>.from(rawSub),
      );
    }
    return UserModel(
      email: map['email'] ?? "",
      createDate: map['createDate'],
      subscription: subscription,
    );
  }

  String toJson() => json.encode(toMap());

  factory UserModel.fromJson(String source) =>
      UserModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() =>
      'UserModel(email: $email, createDate: $createDate, subscription: $subscription)';

  @override
  bool operator ==(covariant UserModel other) {
    if (identical(this, other)) return true;
    return other.email == email && other.createDate == createDate;
  }

  @override
  int get hashCode => email.hashCode ^ createDate.hashCode;
}
