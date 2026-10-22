import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/map_value_parser.dart';

class UserModel {
  final String email;
  final Timestamp? createDate;
  final SubscriptionUserModel? subscription;
  /// Ник Telegram в формате `@username`, пусто если не указан.
  final String? telegramNick;

  UserModel({
    required this.email,
    this.createDate,
    required this.subscription,
    this.telegramNick,
  });

  bool get hasTelegramNick {
    final t = (telegramNick ?? '').trim();
    return t.isNotEmpty && t != '@';
  }

  /// Нормализация ввода: пусто или `@username`.
  static String normalizeTelegramNick(String raw) {
    var t = raw.trim();
    if (t.isEmpty) return '';
    if (!t.startsWith('@')) t = '@$t';
    while (t.startsWith('@@')) {
      t = t.substring(1);
    }
    if (t == '@') return '';
    return t;
  }

  UserModel copyWith({
    String? email,
    Timestamp? createDate,
    Object? subscription = _unset,
    Object? telegramNick = _unset,
  }) {
    return UserModel(
      email: email ?? this.email,
      createDate: createDate ?? this.createDate,
      subscription: identical(subscription, _unset)
          ? this.subscription
          : subscription as SubscriptionUserModel?,
      telegramNick: identical(telegramNick, _unset)
          ? this.telegramNick
          : telegramNick as String?,
    );
  }

  static const Object _unset = Object();

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'email': email,
      'createDate': createDate,
      'subscription': subscription?.toMap(),
      'telegramNick': telegramNick,
    };
  }

  Map<String, dynamic> toShared() {
    return <String, dynamic>{
      'email': email,
      'createDate': createDate?.millisecondsSinceEpoch,
      'subscription': subscription?.toMap(),
      'telegramNick': telegramNick,
    };
  }

  static Timestamp? _asTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value;
    final ms = MapValueParser.toEpochMs(value);
    if (ms == null) return null;
    return Timestamp.fromMillisecondsSinceEpoch(ms);
  }

  factory UserModel.fromShared(Map<String, dynamic> map) {
    SubscriptionUserModel? subscription;
    final rawSub = map['subscription'];
    if (rawSub is Map) {
      subscription = SubscriptionUserModel.fromMap(
        Map<String, dynamic>.from(rawSub),
      );
    }
    return UserModel(
      email: map['email'] ?? '',
      createDate: _asTimestamp(map['createDate']),
      subscription: subscription,
      telegramNick: map['telegramNick']?.toString(),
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
      email: map['email'] ?? '',
      createDate: _asTimestamp(map['createDate']),
      subscription: subscription,
      telegramNick: map['telegramNick']?.toString(),
    );
  }

  String toJson() => json.encode(toMap());

  factory UserModel.fromJson(String source) =>
      UserModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() =>
      'UserModel(email: $email, telegramNick: $telegramNick, createDate: $createDate, subscription: $subscription)';

  @override
  bool operator ==(covariant UserModel other) {
    if (identical(this, other)) return true;
    return other.email == email &&
        other.createDate == createDate &&
        other.telegramNick == telegramNick;
  }

  @override
  int get hashCode =>
      email.hashCode ^ createDate.hashCode ^ telegramNick.hashCode;
}
