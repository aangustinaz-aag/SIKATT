import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'firebase_options.dart';
import 'services/app_state.dart';
import 'ui/auth_pages.dart';
import 'ui/common.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!DefaultFirebaseOptions.isConfigured) {
    runApp(const _NotConfigured());
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(ChangeNotifierProvider(create: (_) => AppState(), child: const SikattApp()));
}

class SikattApp extends StatelessWidget {
  const SikattApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (s.loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (s.authUser == null) return const LoginPage();
    if (s.profileError != null || s.user == null) {
      return BlockedPage(message: s.profileError ?? 'Profil tidak ditemukan.');
    }
    if (s.user!.wajibGantiPassword) return const ChangePasswordPage(first: true);
    return const Shell();
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Konfigurasi Firebase belum diisi.\nIsi lib/firebase_options.dart sesuai docs/PANDUAN-SETUP.md.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
}
