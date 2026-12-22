import 'dart:convert';

import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';

const pendingPaymentMaxItems = 8;
const pendingPaymentMaxAge = Duration(days: 7);

List<Map<String, dynamic>> upsertPendingPayment(
  List<Map<String, dynamic>> current,
  Map<String, dynamic> item, {
  DateTime? now,
  int maxItems = pendingPaymentMaxItems,
  Duration maxAge = pendingPaymentMaxAge,
}) {
  final id = item['PaymentId']?.toString() ?? '';
  if (id.isEmpty) {
    return prunePendingPayments(current, now: now, maxAge: maxAge);
  }
  final next = <Map<String, dynamic>>[
    Map<String, dynamic>.from(item),
    ...current.where((e) => e['PaymentId']?.toString() != id),
  ];
  if (next.length > maxItems) {
    return prunePendingPayments(
      next.sublist(0, maxItems),
      now: now,
      maxAge: maxAge,
    );
  }
  return prunePendingPayments(next, now: now, maxAge: maxAge);
}

List<Map<String, dynamic>> removePendingPayment(
  List<Map<String, dynamic>> current,
  String paymentId,
) {
  final id = paymentId.trim();
  if (id.isEmpty) return current;
  return [
    for (final item in current)
      if (item['PaymentId']?.toString() != id) item,
  ];
}

List<Map<String, dynamic>> prunePendingPayments(
  List<Map<String, dynamic>> current, {
  DateTime? now,
  Duration maxAge = pendingPaymentMaxAge,
}) {
  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  return [
    for (final item in current)
      if (_isFresh(item, nowMs: nowMs, maxAge: maxAge)) item,
  ];
}

bool _isFresh(
  Map<String, dynamic> item, {
  required int nowMs,
  required Duration maxAge,
}) {
  final id = item['PaymentId']?.toString() ?? '';
  if (id.isEmpty) return false;
  final savedAt = int.tryParse('${item['savedAtMs'] ?? 0}') ?? 0;
  if (savedAt <= 0) return true;
  return nowMs - savedAt <= maxAge.inMilliseconds;
}

class PendingPaymentStore {
  static const _legacyKey = 'pending_tinkoff_payment';
  static const _listKey = 'pending_tinkoff_payments';

  static Future<void> save(PaymentDataModel pay) async {
    if (pay.paymentId.isEmpty) return;
    final items = upsertPendingPayment(readRaw(), _toStoredMap(pay));
    await _write(items);
  }

  static PaymentDataModel? read() {
    final all = readAll();
    if (all.isEmpty) return null;
    return all.first;
  }

  static List<PaymentDataModel> readAll() {
    return [
      for (final item in readRaw()) PaymentDataModel.fromMap(item),
    ];
  }

  static List<String> readIds() {
    return [
      for (final item in readAll())
        if (item.paymentId.isNotEmpty) item.paymentId,
    ];
  }

  static List<Map<String, dynamic>> readRaw() {
    final fromList = _readList();
    if (fromList.isNotEmpty) {
      return prunePendingPayments(fromList);
    }
    final legacy = SharedService.getDataMap(_legacyKey);
    if (legacy == null) return const [];
    return prunePendingPayments([Map<String, dynamic>.from(legacy)]);
  }

  static Future<void> remove(String paymentId) async {
    final items = removePendingPayment(readRaw(), paymentId);
    await _write(items);
  }

  static Future<void> clear() async {
    await SharedService.deleteData(_listKey);
    await SharedService.deleteData(_legacyKey);
  }

  static List<Map<String, dynamic>> _readList() {
    final raw = SharedService.getDataString(_listKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _write(List<Map<String, dynamic>> items) async {
    await SharedService.sendDataString(_listKey, jsonEncode(items));
    if (items.isEmpty) {
      await SharedService.deleteData(_legacyKey);
      return;
    }
    await SharedService.setDataMap(_legacyKey, items.first);
  }

  static Map<String, dynamic> _toStoredMap(PaymentDataModel pay) {
    return {
      'Success': pay.success,
      'ErrorCode': pay.errorCode,
      'TerminalKey': pay.terminalKey,
      'Status': pay.status,
      'PaymentId': pay.paymentId,
      'OrderId': pay.orderId,
      'Amount': pay.amount,
      'PaymentURL': pay.paymentURL,
      'savedAtMs': DateTime.now().millisecondsSinceEpoch,
    };
  }
}
