import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/auth/presentation/login_screen.dart';
import 'package:digistore/features/home/presentation/main_navigation_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) =>
          Scaffold(body: Center(child: Text('Gagal memuat sesi: $err'))),
      data: (user) {
        if (user == null) {
          return const LoginScreen();
        }
        return const MainNavigationScreen();
      },
    );
  }
}
