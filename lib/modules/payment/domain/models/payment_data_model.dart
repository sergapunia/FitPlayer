import 'dart:convert';

class PaymentDataModel {
  final bool success;
  final String errorCode;
  final String terminalKey;
  final String status;
  final String paymentId;
  final String orderId;
  final int amount;
  final String paymentURL;
  PaymentDataModel({
    required this.success,
    required this.errorCode,
    required this.terminalKey,
    required this.status,
    required this.paymentId,
    required this.orderId,
    required this.amount,
    required this.paymentURL,
  });

  PaymentDataModel copyWith({
    bool? success,
    String? errorCode,
    String? terminalKey,
    String? status,
    String? paymentId,
    String? orderId,
    int? amount,
    String? paymentURL,
  }) {
    return PaymentDataModel(
      success: success ?? this.success,
      errorCode: errorCode ?? this.errorCode,
      terminalKey: terminalKey ?? this.terminalKey,
      status: status ?? this.status,
      paymentId: paymentId ?? this.paymentId,
      orderId: orderId ?? this.orderId,
      amount: amount ?? this.amount,
      paymentURL: paymentURL ?? this.paymentURL,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'success': success,
      'errorCode': errorCode,
      'terminalKey': terminalKey,
      'status': status,
      'paymentId': paymentId,
      'orderId': orderId,
      'amount': amount,
      'paymentURL': paymentURL,
    };
  }

  factory PaymentDataModel.fromMap(Map<String, dynamic> map) {
    return PaymentDataModel(
      success: map['Success'] ?? false,
      errorCode: map['ErrorCode'] ?? "",
      terminalKey: map['TerminalKey'] ?? "",
      status: map['Status'] ?? "",
      paymentId: map['PaymentId'] ?? "",
      orderId: map['OrderId'] ?? "",
      amount: map['Amount'] ?? 0,
      paymentURL: map['PaymentURL'] ?? "",
    );
  }

  String toJson() => json.encode(toMap());

  factory PaymentDataModel.fromJson(String source) =>
      PaymentDataModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'PaymentDataModel(success: $success, errorCode: $errorCode, terminalKey: $terminalKey, status: $status, paymentId: $paymentId, orderId: $orderId, amount: $amount, paymentURL: $paymentURL)';
  }

  @override
  bool operator ==(covariant PaymentDataModel other) {
    if (identical(this, other)) return true;

    return other.success == success &&
        other.errorCode == errorCode &&
        other.terminalKey == terminalKey &&
        other.status == status &&
        other.paymentId == paymentId &&
        other.orderId == orderId &&
        other.amount == amount &&
        other.paymentURL == paymentURL;
  }

  @override
  int get hashCode {
    return success.hashCode ^
        errorCode.hashCode ^
        terminalKey.hashCode ^
        status.hashCode ^
        paymentId.hashCode ^
        orderId.hashCode ^
        amount.hashCode ^
        paymentURL.hashCode;
  }
}
