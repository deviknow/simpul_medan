import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/helpers.dart';

class AddressFormPage extends StatefulWidget {
  const AddressFormPage({super.key});
  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  final _db = Supabase.instance.client;
  final _label = TextEditingController(text: 'Rumah');
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _street = TextEditingController();
  final _district = TextEditingController();
  final _city = TextEditingController(text: 'Medan');
  final _postal = TextEditingController();
  bool _default = false, _busy = false;

  String? _validate() {
    if (_name.text.trim().length < 2) return 'Nama penerima wajib diisi';
    if (!RegExp(r'^(\+62|62|0)8[0-9]{8,12}$')
        .hasMatch(_phone.text.trim().replaceAll(RegExp(r'[\s-]'), ''))) {
      return 'Nomor telepon tidak valid (contoh 081234567890)';
    }
    if (_street.text.trim().length < 5) return 'Alamat lengkap wajib diisi';
    if (_city.text.trim().isEmpty) return 'Kota wajib diisi';
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    if (err != null) {
      showMsg(context, err);
      return;
    }
    setState(() => _busy = true);
    try {
      final existing = await _db.from('addresses').select('id').limit(1);
      await _db.from('addresses').insert({
        'user_id': _db.auth.currentUser!.id,
        'label': _label.text.trim().isEmpty ? 'Rumah' : _label.text.trim(),
        'recipient_name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'street': _street.text.trim(),
        'district': _district.text.trim().isEmpty
            ? null
            : _district.text.trim(),
        'city': _city.text.trim(),
        'postal_code': _postal.text.trim().isEmpty ? null : _postal.text.trim(),
        'is_default': _default || existing.isEmpty,
      });
      if (mounted) context.pop(true);
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _label,
      _name,
      _phone,
      _street,
      _district,
      _city,
      _postal,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget f(
      TextEditingController c,
      String l, {
      TextInputType? t,
      int lines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: t,
        maxLines: lines,
        decoration: InputDecoration(labelText: l),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Alamat')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  f(_label, 'Label (Rumah, Kantor, ...)'),
                  f(_name, 'Nama penerima'),
                  f(_phone, 'Nomor telepon', t: TextInputType.phone),
                  f(
                    _street,
                    'Alamat lengkap (jalan, nomor, kelurahan)',
                    lines: 2,
                  ),
                  f(_district, 'Kecamatan'),
                  f(_city, 'Kota'),
                  f(_postal, 'Kode pos', t: TextInputType.number),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Jadikan alamat utama'),
                    value: _default,
                    onChanged: (v) => setState(() => _default = v),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Simpan Alamat'),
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
