import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../logic/auth_provider.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;

  String? _validate() {
    if (_name.text.trim().length < 2) return 'Nama minimal 2 karakter';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      return 'Format email tidak valid';
    }
    if (!RegExp(r'^(\+62|62|0)8[0-9]{8,12}$')
        .hasMatch(_phone.text.trim().replaceAll(RegExp(r'[\s-]'), ''))) {
      return 'Nomor telepon tidak valid (contoh 081234567890)';
    }
    if (_pass.text.length < 6) return 'Password minimal 6 karakter';
    if (_pass.text != _pass2.text) return 'Konfirmasi password tidak sama';
    return null;
  }

  Future<void> _submit() async {
    final err = _validate();
    if (err != null) {
      showMsg(context, err);
      return;
    }
    setState(() => _busy = true);
    try {
      await context
          .read<AuthProvider>()
          .signUp(_name.text, _email.text, _phone.text, _pass.text);
    } on AuthException catch (e) {
      if (mounted) showMsg(context, e.message);
    } catch (_) {
      if (mounted) showMsg(context, 'Gagal mendaftar. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label,
            {bool obscure = false, TextInputType? type}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
            controller: c,
            obscureText: obscure,
            keyboardType: type,
            decoration: InputDecoration(labelText: label),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Akun'),
        leading: BackButton(onPressed: () => context.go('/login')),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  field(_name, 'Nama lengkap'),
                  field(_email, 'Email', type: TextInputType.emailAddress),
                  field(_phone, 'Nomor telepon', type: TextInputType.phone),
                  field(_pass, 'Password', obscure: true),
                  field(_pass2, 'Ulangi password', obscure: true),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('Daftar'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Sudah punya akun? Masuk',
                        style: TextStyle(color: AppColors.green)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}