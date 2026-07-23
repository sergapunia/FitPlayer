// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

import 'package:flutter/foundation.dart';

class StatusPayModel {
  final bool succes;
  final String errorCode;
  final String message;
  final String terminalKey;
  final String status;
  final String paymentId;
  final String orderId;
  final List<Map<String, dynamic>> params;
  final int amount;
  StatusPayModel({
    required this.succes,
    required this.errorCode,
    required this.message,
    required this.terminalKey,
    required this.status,
    required this.paymentId,
    required this.orderId,
    required this.params,
    required this.amount,
  });

  StatusPayModel copyWith({
    bool? succes,
    String? errorCode,
    String? message,
    String? terminalKey,
    String? status,
    String? paymentId,
    String? orderId,
    List<Map<String, dynamic>>? params,
    int? amount,
  }) {
    return StatusPayModel(
      succes: succes ?? this.succes,
      errorCode: errorCode ?? this.errorCode,
      message: message ?? this.message,
      terminalKey: terminalKey ?? this.terminalKey,
      status: status ?? this.status,
      paymentId: paymentId ?? this.paymentId,
      orderId: orderId ?? this.orderId,
      params: params ?? this.params,
      amount: amount ?? this.amount,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'succes': succes,
      'errorCode': errorCode,
      'message': message,
      'terminalKey': terminalKey,
      'status': status,
      'paymentId': paymentId,
      'orderId': orderId,
      'params': params,
      'amount': amount,
    };
  }

  factory StatusPayModel.fromMap(Map<String, dynamic> map) {
    return StatusPayModel(
      succes: map['Succes'] ?? false,
      errorCode: map['ErrorCode'] ?? "",
      message: map['Message'] ?? "",
      terminalKey: map['TerminalKey'] ?? "",
      status: map['Status'] ?? "",
      paymentId: map['PaymentId'] ?? "",
      orderId: map['OrderId'] ?? "",
      params: List<Map<String, dynamic>>.from(map["Params"] ?? []),
      amount: map['Amount'] ?? 0,
    );
  }

  String toJson() => json.encode(toMap());

  factory StatusPayModel.fromJson(String source) =>
      StatusPayModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'StatusPayModel(succes: $succes, errorCode: $errorCode, message: $message, terminalKey: $terminalKey, status: $status, paymentId: $paymentId, orderId: $orderId, params: $params, amount: $amount)';
  }

  @override
  bool operator ==(covariant StatusPayModel other) {
    if (identical(this, other)) return true;

    return other.succes == succes &&
        other.errorCode == errorCode &&
        other.message == message &&
        other.terminalKey == terminalKey &&
        other.status == status &&
        other.paymentId == paymentId &&
        other.orderId == orderId &&
        listEquals(other.params, params) &&
        other.amount == amount;
  }

  @override
  int get hashCode {
    return succes.hashCode ^
        errorCode.hashCode ^
        message.hashCode ^
        terminalKey.hashCode ^
        status.hashCode ^
        paymentId.hashCode ^
        orderId.hashCode ^
        params.hashCode ^
        amount.hashCode;
  }
}
