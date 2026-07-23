import 'dart:convert';
import 'dart:developer';
import 'package:crypto/crypto.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/tinkof_terminal_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/tinkof_terminal_repo.dart';
import "package:http/http.dart" as http;

class TinkofPaymentRepo {
  final String _baseUrl = 'https://securepay.tinkoff.ru/v2';
  String _generateToken(
    Map<String, dynamic> params,
    TinkofTerminalModel terminal,
  ) {
    final tokenParams = Map<String, dynamic>.from(params);
    tokenParams['Password'] = terminal.password;

    // Удаляем вложенные параметры из расчёта токена
    final filteredKeys =
        tokenParams.keys.where((key) {
          final value = tokenParams[key];
          return value is! Map && value is! List;
        }).toList();

    filteredKeys.sort();

    final tokenString = filteredKeys.map((key) => '${tokenParams[key]}').join();
    log('Строка для Token: $tokenString');

    final token = sha256.convert(utf8.encode(tokenString)).toString();
    log('Сгенерированный Token: $token');

    return token;
  }

  Future<PaymentDataModel?> createPayment({
    required int amount,
    required String orderId,
    required String description,
    String? customerKey,
    String? email,
    String? phone,
  }) async {
    final terminal = TinkofTerminalRepo.currentTerminal;
    final params = <String, dynamic>{
      'TerminalKey': terminal.id,
      'Amount': amount,
      'OrderId': orderId,
      'Description': description,
    };
    if (customerKey != null) params['CustomerKey'] = customerKey;
    if (email != null || phone != null) {
      params['Receipt'] = {
        'Email': email,
        'Phone': phone,
        'Taxation': 'osn',
        'Items': [
          {
            'Name': description,
            'Price': amount,
            'Quantity': 1,
            'Amount': amount,
            'Tax': 'vat10',
          },
        ],
      };
    }
    String token = _generateToken(params, terminal);
    params['Token'] = token;
    log('Параметры запроса: ${jsonEncode(Map.from(params)..remove('Token'))}');
    final url = Uri.parse('$_baseUrl/Init');
    log('URL: $url');
    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(params),
      );

      log('Status Code: ${response.statusCode}');
      log('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        return PaymentDataModel.fromMap(jsonDecode(response.body));
      } else {
        log('Ошибка Tinkoff: ${response.body}');
        return null;
      }
    } catch (e) {
      log('Exception: $e');
      return null;
    }
  }

  Future<StatusPayModel?> checkPaymentStatus(String paymentId) async {
    final terminal = TinkofTerminalRepo.currentTerminal;
    final params = {'TerminalKey': terminal.id, 'PaymentId': paymentId};
    final tokenParams = Map<String, dynamic>.from(params);
    tokenParams['Password'] = terminal.password;
    final sortedKeys = tokenParams.keys.toList()..sort();
    final tokenString = sortedKeys.map((key) => '${tokenParams[key]}').join();
    final token = sha256.convert(utf8.encode(tokenString)).toString();
    params['Token'] = token;
    final url = Uri.parse('$_baseUrl/GetState');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(params),
      );
      log('Check payment status response code: ${response.statusCode}');
      log('Response body: ${response.body}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['Success'] == true) {
          log("Status payment $data");
          return StatusPayModel.fromMap(data);
        } else {
          log('Ошибка в ответе: ${data['Message']}');
          return null;
        }
      } else {
        log('Ошибка запроса: HTTP ${response.statusCode}');
        return null;
      }
    } catch (e) {
      log('Exception при проверке статуса оплаты: $e');
      return null;
    }
  }

  Future<bool> cancelPayment({
    required String paymentId,
    required int amount, // сумма отменяемого платежа в копейках
  }) async {
    final terminal = TinkofTerminalRepo.currentTerminal;

    final params = {
      'TerminalKey': terminal.id,
      'PaymentId': paymentId,
      'Amount': amount,
    };

    // Формируем токен
    final tokenParams = Map<String, dynamic>.from(params);
    tokenParams['Password'] = terminal.password;

    final sortedKeys = tokenParams.keys.toList()..sort();

    final tokenString = sortedKeys.map((k) => '${tokenParams[k]}').join();

    final token = sha256.convert(utf8.encode(tokenString)).toString();

    params['Token'] = token;

    final url = Uri.parse(
      '$_baseUrl/Cancel',
    ); // или другой endpoint из доки для cancel операции

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(params),
      );

      log('Cancel payment response code: ${response.statusCode}');
      log('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['Success'] == true;
      } else {
        log('Cancel payment failed with status: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      log('Exception during cancelPayment: $e');
      return false;
    }
  }
}
