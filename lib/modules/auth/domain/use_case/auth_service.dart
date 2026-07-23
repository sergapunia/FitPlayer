import 'dart:convert';
import 'package:http/http.dart' as http;

class AuthResult {
  final bool success;
  final String? token;
  final String? userId;
  final String? message;

  const AuthResult({
    required this.success,
    this.token,
    this.userId,
    this.message,
  });
}

class AuthService {
  static final AuthService shared = AuthService._();

  String _baseUrl = '';
  String? _token;
  String? _userId;

  AuthService._();

  void configure({required String baseUrl}) {
    _baseUrl = baseUrl;
  }

  String? get token => _token;
  String? get userId => _userId;

  void setSession({required String token, required String userId}) {
    _token = token;
    _userId = userId;
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/login');
    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (res.statusCode < 200 || res.statusCode > 299) {
      return const AuthResult(
        success: false,
        message: 'Неверные учетные данные',
      );
    }

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final token = json['token'] as String?;
    final userId = (json['userId'] ?? json['id']) as String?;
    if (token == null || userId == null) {
      return const AuthResult(
        success: false,
        message: 'Некорректный ответ сервера',
      );
    }

    _token = token;
    _userId = userId;
    return AuthResult(success: true, token: token, userId: userId);
  }
}
