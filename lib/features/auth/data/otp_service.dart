import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:digistore/core/config/midtrans_config.dart';

final otpServiceProvider = Provider<OtpService>((ref) => OtpService());

class OtpSendResult {
  final String otpToken;
  final int expiresInSeconds;

  const OtpSendResult({
    required this.otpToken,
    required this.expiresInSeconds,
  });
}

class OtpService {
  String get _baseUrl => MidtransConfig.backendBaseUrl;

  Future<OtpSendResult> sendOtp({
    required String email,
    required String name,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/api/send-otp'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim(),
        'name': name.trim(),
      }),
    );

    final body = _decodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final token = body['otpToken']?.toString() ?? '';
      if (token.isEmpty) {
        throw 'Respons OTP dari server tidak lengkap.';
      }
      return OtpSendResult(
        otpToken: token,
        expiresInSeconds: (body['expiresInSeconds'] as num?)?.toInt() ?? 600,
      );
    }

    throw _extractErrorMessage(
      body,
      'Gagal mengirim kode OTP (HTTP ${response.statusCode}).',
    );
  }

  Future<void> verifyOtp({
    required String email,
    required String otp,
    required String otpToken,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/api/verify-otp'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim(),
        'otp': otp.trim(),
        'otpToken': otpToken,
      }),
    );

    final body = _decodeJson(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['verified'] == true) {
      return;
    }

    throw _extractErrorMessage(
      body,
      'Kode OTP tidak valid (HTTP ${response.statusCode}).',
    );
  }

  /// Mengirim kode OTP 6 digit untuk alur reset password (template SP026).
  Future<OtpSendResult> sendResetOtp({
    required String email,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/api/send-reset-otp'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim(),
      }),
    );

    final body = _decodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final token = body['otpToken']?.toString() ?? '';
      if (token.isEmpty) {
        throw 'Respons OTP reset password dari server tidak lengkap.';
      }
      return OtpSendResult(
        otpToken: token,
        expiresInSeconds: (body['expiresInSeconds'] as num?)?.toInt() ?? 600,
      );
    }

    throw _extractErrorMessage(
      body,
      'Gagal mengirim kode OTP reset password (HTTP ${response.statusCode}).',
    );
  }

  /// Memverifikasi OTP dan mengganti kata sandi pengguna di Firebase Auth.
  Future<void> resetPasswordWithOtp({
    required String email,
    required String otp,
    required String otpToken,
    required String newPassword,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/api/reset-password-otp'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim(),
        'otp': otp.trim(),
        'otpToken': otpToken,
        'newPassword': newPassword,
      }),
    );

    final body = _decodeJson(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['ok'] == true) {
      return;
    }

    throw _extractErrorMessage(
      body,
      'Gagal mengatur ulang kata sandi (HTTP ${response.statusCode}).',
    );
  }

  String _extractErrorMessage(Map<String, dynamic> body, String fallback) {
    final error = body['error'];
    if (error is String && error.isNotEmpty) {
      return error;
    }
    if (error is Map) {
      final message = error['message']?.toString();
      final code = error['code']?.toString();
      if (message != null && message.isNotEmpty) {
        return code != null && code.isNotEmpty ? '$message ($code)' : message;
      }
      if (code != null && code.isNotEmpty) {
        return '$fallback ($code)';
      }
    }
    final message = body['message']?.toString();
    if (message != null && message.isNotEmpty) {
      return message;
    }
    return fallback;
  }

  Map<String, dynamic> _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return {};
    } catch (_) {
      return {};
    }
  }
}
