import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/helpers.dart';

class PartnerResubmitPage extends StatefulWidget {
  final Map<String, dynamic> store;
  const PartnerResubmitPage({super.key, required this.store});
  @override
  State<PartnerResubmitPage> createState() => _PartnerResubmitPageState();
}

class _PartnerResubmitPageState extends State<PartnerResubmitPage> {
  late final _name = TextEditingController(text: widget.store['name']);
  late final _desc = TextEditingController(
    text: widget.store['description'] ?? '',
  );
  late final _city = TextEditingController(
    text: widget.store['city'] ?? 'Medan',
  );
  late final _addr = TextEditingController(text: widget.store['address'] ?? '');
  late final _phone = TextEditingController(text: widget.store['phone'] ?? '');
  late final _social = TextEditingController(
    text: widget.store['social_link'] ?? '',
  );
  late String? _type = widget.store['product_type'];
  bool _busy = false;

  static const _types = ['Makanan', 'Minuman', 'Kerajinan', 'Lainnya'];

  Future<void> _submit() async {
    final phone = _phone.text.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (_name.text.trim().length < 3)
      return showMsg(context, 'Nama toko minimal 3 karakter');
    if (_type == null) return showMsg(context, 'Pilih jenis produk');
    if (_desc.text.trim().length < 20)
      return showMsg(context, 'Deskripsi minimal 20 karakter');
    if (_addr.text.trim().length < 10)
      return showMsg(context, 'Alamat minimal 10 karakter');
    if (!RegExp(r'^(\+62|62|0)8[0-9]{8,12}$').hasMatch(phone)) {
      return showMsg(context, 'Nomor telepon tidak valid');
    }
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc(
        'resubmit_partner',
        params: {
          'p_store_name': _name.text.trim(),
          'p_description': _desc.text.trim(),
          'p_city': _city.text.trim(),
          'p_address': _addr.text.trim(),
          'p_phone': phone,
          'p_product_type': _type,
          'p_social_link': _social.text.trim().isEmpty
              ? null
              : _social.text.trim(),
        },
      );
      if (!mounted) return;
      showMsg(context, 'Pengajuan dikirim ulang');
      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _city, _addr, _phone, _social]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _f(
    TextEditingController c,
    String l, {
    int lines = 1,
    TextInputType? t,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      maxLines: lines,
      keyboardType: t,
      decoration: InputDecoration(labelText: l),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Perbaiki Pengajuan')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if ((widget.store['review_note'] as String?)?.isNotEmpty ??
                    false)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDECEA),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Alasan penolakan: ${widget.store['review_note']}',
                    ),
                  ),
                _f(_name, 'Nama toko'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: DropdownButtonFormField<String>(
                    initialValue: _types.contains(_type) ? _type : null,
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
                _f(_phone, 'Nomor telepon / WhatsApp', t: TextInputType.phone),
                _f(_social, 'Link Instagram / TikTok (opsional)'),
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  child: const Text('Ajukan Ulang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
