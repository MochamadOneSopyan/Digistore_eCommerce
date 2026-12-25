import 'package:flutter_dotenv/flutter_dotenv.dart';

class MidtransConfig {
  static const String defaultBackendBaseUrl = 'https://digistore-rosy.vercel.app';

  static String get backendBaseUrl {
    final fromEnv = dotenv.isInitialized
        ? dotenv.env['MIDTRANS_BACKEND_URL']?.trim()
        : null;
    final raw = (fromEnv != null && fromEnv.isNotEmpty)
        ? fromEnv
        : defaultBackendBaseUrl;
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  static String get clientKey =>
      dotenv.isInitialized ? (dotenv.env['MIDTRANS_CLIENT_KEY']?.trim() ?? '') : '';

  static bool get isProduction =>
      dotenv.isInitialized &&
      (dotenv.env['MIDTRANS_IS_PRODUCTION']?.toLowerCase() ?? 'false') == 'true';

  static bool get isConfigured => backendBaseUrl.isNotEmpty;

  static String get createTransactionUrl => '$backendBaseUrl/api/create-transaction';

  static String statusApiUrl(String orderId) =>
      '$backendBaseUrl/api/status?orderId=${Uri.encodeQueryComponent(orderId)}';

  static const String finishCallbackUrl = 'https://digistore.app/payment/finish';
}
