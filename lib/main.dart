import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/auth/presentation/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Abaikan jika file .env belum tersedia
  }
  await initializeDateFormatting('id_ID', null);
  await Firebase.initializeApp();
  runApp(const ProviderScope(child: DigiStoreApp()));
}

class DigiStoreApp extends StatelessWidget {
  const DigiStoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DigiStore',
      debugShowCheckedModeBanner: false,
      scrollBehavior: LenisScrollBehavior(),
      theme: DigiTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}
