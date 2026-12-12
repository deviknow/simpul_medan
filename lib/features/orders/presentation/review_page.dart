import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/helpers.dart';
import '../../partner/data/partner_repo.dart';

class ReviewPage extends StatefulWidget {
  final String orderId;
  const ReviewPage({super.key, required this.orderId});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _Draft {
  int rating = 5;
  final comment = TextEditingController();
  XFile? photo;
}

class _ReviewPageState extends State<ReviewPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _items = [];
  final Map<String, _Draft> _drafts = {};
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _db.rpc(
        'reviewable_items',
        params: {'p_order_id': widget.orderId},
      );
      _items = List<Map<String, dynamic>>.from(r as List);
      for (final i in _items) {
        if (i['delivered'] == true && i['reviewed'] != true) {
          _drafts.putIfAbsent(i['id'], () => _Draft());
        }
      }
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickPhoto(_Draft d) async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 75,
    );
    if (f != null) setState(() => d.photo = f);
  }

  Future<void> _submit() async {
    if (_drafts.isEmpty) return;
    setState(() => _busy = true);
    int ok = 0;
    String? err;
    for (final e in _drafts.entries.toList()) {
      final d = e.value;
      try {
        String? url;
        if (d.photo != null) {
          url = await PartnerRepo.upload(
            'review-photos',
            _db.auth.currentUser!.id,
            d.photo!,
          );
        }
        final c = d.comment.text.trim();
        await _db.rpc(
          'submit_review',
          params: {
            'p_item_id': e.key,
            'p_rating': d.rating,
            'p_comment': c.isEmpty ? null : c,
            'p_photo': url,
          },
        );
        ok++;
        _drafts.remove(e.key);
      } on PostgrestException catch (x) {
        err = x.message;
      } on StorageException catch (x) {
        err = 'Upload foto gagal: ${x.message}';
      } catch (x) {
        err = '$x'.replaceFirst('Exception: ', '');
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) showMsg(context, err);
    if (ok > 0) {
      showMsg(context, 'Terima kasih! $ok penilaian terkirim');
      await _load();
      if (_drafts.isEmpty && mounted) Navigator.pop(context, true);
    }
  }

  @override
  void dispose() {
    for (final d in _drafts.values) {
      d.comment.dispose();
    }
    super.dispose();
  }

  Widget _stars(_Draft d) => Row(
    children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38, minHeight: 48),
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() => d.rating = i),
          icon: Icon(
            Icons.star,
            size: 34,
            color: i <= d.rating ? AppColors.orange : const Color(0xFFE0DACF),
          ),
        ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          const [
            '',
            'Buruk',
            'Kurang',
            'Cukup',
            'Bagus',
            'Sangat bagus',
          ][d.rating],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Beri Penilaian')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Gagal memuat\n$_error'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final i in _items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.green,
                          ),
                        ),
                        Text(
                          i['store'] ?? '',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (i['reviewed'] == true)
                          Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                size: 18,
                                color: AppColors.green,
                              ),
                              Text(
                                '  Sudah dinilai ★ ${i['rating']}',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ],
                          )
                        else if (i['delivered'] != true)
                          const Text(
                            'Bisa dinilai setelah produk ini diterima.',
                            style: TextStyle(color: AppColors.muted),
                          )
                        else ...[
                          _stars(_drafts[i['id']]!),
                          TextField(
                            controller: _drafts[i['id']]!.comment,
                            maxLines: 3,
                            maxLength: 300,
                            decoration: const InputDecoration(
                              hintText: 'Ceritakan pengalamanmu (opsional)',
                            ),
                          ),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _pickPhoto(_drafts[i['id']]!),
                                icon: const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _drafts[i['id']]!.photo == null
                                      ? 'Tambah foto'
                                      : 'Ganti foto',
                                ),
                              ),
                              if (_drafts[i['id']]!.photo != null)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    _drafts[i['id']]!.photo!.name,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: _drafts.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: ElevatedButton(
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
                      : Text('Kirim Penilaian (${_drafts.length})'),
                ),
              ),
            ),
    );
  }
}
