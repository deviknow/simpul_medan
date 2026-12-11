import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../data/partner_repo.dart';

class StoreProfilePage extends StatefulWidget {
  const StoreProfilePage({super.key});
  @override
  State<StoreProfilePage> createState() => _StoreProfilePageState();
}

class _StoreProfilePageState extends State<StoreProfilePage> {
  final _db = Supabase.instance.client;
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _city = TextEditingController();
  final _addr = TextEditingController();
  final _social = {
    'instagram': TextEditingController(),
    'tiktok': TextEditingController(),
    'facebook': TextEditingController(),
  };
  Map<String, dynamic>? _store;
  bool _loading = true, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await PartnerRepo.myStore();
    if (s != null) {
      _name.text = s['name'];
      _desc.text = s['description'] ?? '';
      _city.text = s['city'] ?? '';
      _addr.text = s['address'] ?? '';
      for (final m in List<Map<String, dynamic>>.from(
        s['store_social_media'],
      )) {
        _social[m['platform']]?.text = m['url'];
      }
    }
    if (mounted) {
      setState(() {
        _store = s;
        _loading = false;
      });
    }
  }

  Future<void> _logo() async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 80,
    );
    if (f == null) return;
    try {
      final url = await PartnerRepo.upload('store-logos', _store!['id'], f);
      await _db
          .from('stores')
          .update({'logo_url': url})
          .eq('id', _store!['id']);
      await _load();
      if (mounted) showMsg(context, 'Logo diperbarui');
    } on StorageException catch (e) {
      if (mounted) showMsg(context, 'Upload gagal: ${e.message}');
    } catch (e) {
      if (mounted) showMsg(context, '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2)
      return showMsg(context, 'Nama toko wajib diisi');
    setState(() => _busy = true);
    try {
      final id = _store!['id'];
      await _db
          .from('stores')
          .update({
            'name': _name.text.trim(),
            'description': _desc.text.trim(),
            'city': _city.text.trim(),
            'address': _addr.text.trim(),
          })
          .eq('id', id);
      for (final e in _social.entries) {
        final url = e.value.text.trim();
        if (url.isEmpty) {
          await _db
              .from('store_social_media')
              .delete()
              .eq('store_id', id)
              .eq('platform', e.key);
        } else {
          await _db.from('store_social_media').upsert({
            'store_id': id,
            'platform': e.key,
            'url': url,
          }, onConflict: 'store_id,platform');
        }
      }
      if (mounted) showMsg(context, 'Profil toko disimpan');
    } on PostgrestException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _city, _addr, ..._social.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _f(TextEditingController c, String l, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: c,
      maxLines: lines,
      decoration: InputDecoration(labelText: l),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_store == null)
      return const Center(child: Text('Akunmu belum terhubung ke toko'));
    final logo = _store!['logo_url'] as String?;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: InkWell(
                  onTap: _logo,
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.soft,
                    backgroundImage: logo == null ? null : NetworkImage(logo),
                    child: logo == null
                        ? const Icon(
                            Icons.add_a_photo_outlined,
                            color: AppColors.green,
                          )
                        : null,
                  ),
                ),
              ),
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                    'Ketuk untuk ganti logo',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              ),
              _f(_name, 'Nama toko'),
              _f(_desc, 'Deskripsi toko', lines: 3),
              _f(_city, 'Kota'),
              _f(_addr, 'Alamat toko', lines: 2),
              const Text(
                'Media sosial (kosongkan untuk menghapus)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 10),
              _f(_social['instagram']!, 'URL Instagram'),
              _f(_social['tiktok']!, 'URL TikTok'),
              _f(_social['facebook']!, 'URL Facebook'),
              ElevatedButton(
                onPressed: _busy ? null : _save,
                child: const Text('Simpan Profil Toko'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
