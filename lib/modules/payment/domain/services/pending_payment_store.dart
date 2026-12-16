import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';

class PendingPaymentStore {
  static const _key = 'pending_tinkoff_payment';

  static Future<void> save(PaymentDataModel pay) async {
    if (pay.paymentId.isEmpty) return;
    await SharedService.setDataMap(_key, {
      'Success': pay.success,
      'ErrorCode': pay.errorCode,
      'TerminalKey': pay.terminalKey,
      'Status': pay.status,
      'PaymentId': pay.paymentId,
      'OrderId': pay.orderId,
      'Amount': pay.amount,
      'PaymentURL': pay.paymentURL,
      'savedAtMs': DateTime.now().millisecondsSinceEpoch,
    });
  }

  static PaymentDataModel? read() {
    final map = SharedService.getDataMap(_key);
    if (map == null) return null;
    final id = map['PaymentId']?.toString() ?? '';
    if (id.isEmpty) return null;
    final savedAt = int.tryParse('${map['savedAtMs'] ?? 0}') ?? 0;

    if (savedAt > 0) {
      final age = DateTime.now().millisecondsSinceEpoch - savedAt;
      if (age > const Duration(days: 7).inMilliseconds) {
        return null;
      }
    }
    return PaymentDataModel.fromMap(map);
  }

  static Future<void> clear() async {
    await SharedService.deleteData(_key);
  }
}
