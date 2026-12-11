import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../logic/auth_provider.dart';

class PartnerRegisterPage extends StatefulWidget {
  const PartnerRegisterPage({super.key});
  @override
  State<PartnerRegisterPage> createState() => _PartnerRegisterPageState();
}

class _PartnerRegisterPageState extends State<PartnerRegisterPage> {
  final _owner = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _store = TextEditingController();
  final _desc = TextEditingController();
  final _city = TextEditingController(text: 'Medan');
  final _addr = TextEditingController();
  final _social = TextEditingController();
  String? _type;
  bool _agree = false, _busy = false;

  static const _types = ['Makanan', 'Minuman', 'Kerajinan', 'Lainnya'];

  String _cleanPhone() => _phone.text.trim().replaceAll(RegExp(r'[\s-]'), '');

  String? _validate() {
    if (_owner.text.trim().length < 2) return 'Nama pemilik wajib diisi';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      return 'Format email tidak valid';
    }
    if (!RegExp(r'^(\+62|62|0)8[0-9]{8,12}$').hasMatch(_cleanPhone())) {
      return 'Nomor telepon tidak valid (contoh 081234567890)';
    }
    if (_pass.text.length < 6) return 'Password minimal 6 karakter';
    if (_pass.text != _pass2.text) return 'Konfirmasi password tidak sama';
    if (_store.text.trim().length < 3) return 'Nama toko minimal 3 karakter';
    if (_type == null) return 'Pilih jenis produk';
    if (_desc.text.trim().length < 20)
      return 'Deskripsi toko minimal 20 karakter';
    if (_city.text.trim().isEmpty) return 'Kota wajib diisi';
    if (_addr.text.trim().length < 10) return 'Alamat toko minimal 10 karakter';
    if (!_agree) return 'Centang pernyataan data benar terlebih dahulu';
    return null;
  }

  Future<void> _submit() async {
    final err = _validate();
    if (err != null) return showMsg(context, err);
    setState(() => _busy = true);
    final auth = context.read<AuthProvider>();
    final db = Supabase.instance.client;
    try {
      await auth.signUp(_owner.text, _email.text, _cleanPhone(), _pass.text);
      if (db.auth.currentSession == null) {
        throw AuthFailure(
          'Akun dibuat, tetapi belum bisa masuk otomatis. Coba login, lalu hubungi Admin.',
        );
      }
      await db.rpc(
        'register_partner',
        params: {
          'p_store_name': _store.text.trim(),
          'p_description': _desc.text.trim(),
          'p_city': _city.text.trim(),
          'p_address': _addr.text.trim(),
          'p_phone': _cleanPhone(),
          'p_product_type': _type,
          'p_social_link': _social.text.trim().isEmpty
              ? null
              : _social.text.trim(),
        },
      );
      await auth.refreshProfile(); // router otomatis ke layar status pengajuan
    } on AuthFailure catch (e) {
      if (mounted) showMsg(context, e.message);
    } on PostgrestException catch (e) {
      if (mounted)
        showMsg(
          context,
          'Akun dibuat, tetapi pengajuan toko gagal: ${e.message}',
        );
    } catch (_) {
      if (mounted)
        showMsg(context, 'Tidak dapat terhubung. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _owner,
      _email,
      _phone,
      _pass,
      _pass2,
      _store,
      _desc,
      _city,
      _addr,
      _social,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _f(
    TextEditingController c,
    String l, {
    bool obscure = false,
    TextInputType? t,
    int lines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: t,
      maxLines: lines,
      decoration: InputDecoration(labelText: l, hintText: hint),
    ),
  );

  Widget _h(String t) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 12),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: AppColors.green,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Mitra UMKM'),
        leading: BackButton(onPressed: () => context.go('/login')),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _h('Data pemilik (akun login)'),
                  _f(_owner, 'Nama pemilik'),
                  _f(_email, 'Email', t: TextInputType.emailAddress),
                  _f(
                    _phone,
                    'Nomor telepon / WhatsApp',
                    t: TextInputType.phone,
                  ),
                  _f(_pass, 'Password', obscure: true),
                  _f(_pass2, 'Ulangi password', obscure: true),
                  _h('Data toko'),
                  _f(_store, 'Nama toko'),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: DropdownButtonFormField<String>(
                      initialValue: _type,
                      decoration: const InputDecoration(
                        labelText: 'Jenis produk utama',
                      ),
                      items: [
                        for (final t in _types)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (v) => setState(() => _type = v),
                    ),
                  ),
                  _f(_desc, 'Deskripsi toko (min. 20 karakter)', lines: 3),
                  _f(_city, 'Kota'),
                  _f(_addr, 'Alamat toko lengkap', lines: 2),
                  _f(_social, 'Link Instagram / TikTok (opsional)'),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.green,
                    value: _agree,
                    onChanged: (v) => setState(() => _agree = v ?? false),
                    title: const Text(
                      'Saya menyatakan data di atas benar dan bersedia ditinjau oleh Admin.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Kirim Pengajuan'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Sudah punya akun? Masuk'),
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
