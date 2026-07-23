import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../auth/domain/use_case/auth_service.dart';

class SubscriptionStatus {
  final bool active;
  final String? plan;
  final DateTime? validUntil;
  final String? message;

  const SubscriptionStatus({
    required this.active,
    this.plan,
    this.validUntil,
    this.message,
  });
}

class SubscriptionService {
  static final SubscriptionService shared = SubscriptionService._();
  String _baseUrl = '';

  SubscriptionService._();

  void configure({required String baseUrl}) {
    _baseUrl = baseUrl;
  }

  Future<SubscriptionStatus> fetchStatus({required String userId}) async {
    // Демо-режим
    if (_baseUrl.contains('your-backend.example.com')) {
      return const SubscriptionStatus(active: false);
    }

    final token = AuthService.shared.token;
    final uri = Uri.parse(
      '$_baseUrl/subscription/status',
    ).replace(queryParameters: {'userId': userId});
    final res = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );

    if (res.statusCode < 200 || res.statusCode > 299) {
      return const SubscriptionStatus(active: false, message: 'Ошибка запроса');
    }

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final active = json['active'] == true;
    final plan = json['plan'] as String?;
    final validUntilStr = json['validUntil'] as String?;
    final validUntil =
        validUntilStr != null ? DateTime.tryParse(validUntilStr) : null;

    return SubscriptionStatus(
      active: active,
      plan: plan,
      validUntil: validUntil,
    );
  }
}
