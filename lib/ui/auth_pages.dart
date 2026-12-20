import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/app_state.dart';
import 'common.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  String _err(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Email atau password salah.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba lagi nanti.';
        case 'network-request-failed':
          return 'Tidak ada koneksi internet.';
      }
      return e.message ?? e.code;
    }
    return '$e';
  }

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text);
    } catch (e) {
      if (mounted) showMsg(context, _err(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    if (_email.text.trim().isEmpty) {
      showMsg(context, 'Isi email dulu, lalu ketuk Lupa password.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      if (mounted) showMsg(context, 'Tautan reset password dikirim ke email Anda.');
    } catch (e) {
      if (mounted) showMsg(context, _err(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kDark,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 88,
                height: 88,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                child: Image.asset('assets/icon.png'),
              ),
              const SizedBox(height: 16),
              const Text(AppConfig.appName,
                  style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700)),
              const Text(AppConfig.fullName, style: TextStyle(color: Color(0xFFCCFBF1), fontSize: 14)),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AutofillGroup(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pass,
                        obscureText: _hide,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _login(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _hide ? 'Tampilkan password' : 'Sembunyikan password',
                            icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _login,
                        child: _busy
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Masuk'),
                      ),
                      TextButton(onPressed: _forgot, child: const Text('Lupa password?')),
                      const Text('Akun dibuat oleh Admin dari aplikasi atau website.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: kMuted)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class ChangePasswordPage extends StatefulWidget {
  final bool first;
  const ChangePasswordPage({super.key, this.first = false});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _a = TextEditingController();
  final _b = TextEditingController();

  Future<void> _save() async {
    if (_a.text.length < 6) return showMsg(context, 'Password minimal 6 karakter.', error: true);
    if (_a.text != _b.text) return showMsg(context, 'Konfirmasi password tidak sama.', error: true);
    final ok = await runBusy(context, 'Menyimpan password...', () async {
      await FirebaseAuth.instance.currentUser!.updatePassword(_a.text);
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await context.read<AppState>().clearMustChange(uid);
      return true;
    });
    if (ok == true && mounted) {
      showMsg(context, 'Password berhasil diganti.');
      if (!widget.first) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Ganti Password'),
          actions: [
            if (widget.first)
              TextButton(
                onPressed: () => context.read<AppState>().signOut(),
                child: const Text('Keluar', style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              if (widget.first)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text('Ini login pertama Anda. Silakan ganti password awal dari Admin.'),
                ),
              TextField(controller: _a, obscureText: true, decoration: const InputDecoration(labelText: 'Password baru')),
              const SizedBox(height: 12),
              TextField(controller: _b, obscureText: true, decoration: const InputDecoration(labelText: 'Ulangi password baru')),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Simpan')),
            ]),
          ),
        ),
      );
}

class BlockedPage extends StatelessWidget {
  final String message;
  const BlockedPage({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 48, color: kMuted),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.read<AppState>().signOut(), child: const Text('Keluar')),
            ]),
          ),
        ),
      );
}
