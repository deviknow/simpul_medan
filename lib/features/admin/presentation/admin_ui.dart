import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../partner/data/partner_repo.dart';

String slugify(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

Widget tf(
  TextEditingController c,
  String label, {
  TextInputType? type,
  int lines = 1,
  bool enabled = true,
  String? hint,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: c,
    keyboardType: type,
    maxLines: lines,
    enabled: enabled,
    decoration: InputDecoration(labelText: label, hintText: hint),
  ),
);

Future<bool> confirmDialog(BuildContext context, String text) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return r == true;
}

/// Dialog form. [onSave] mengembalikan pesan error (String) atau null jika sukses.
Future<bool> adminForm(
  BuildContext context, {
  required String title,
  required List<Widget> Function(StateSetter setS) fields,
  required Future<String?> Function() onSave,
}) async {
  String? err;
  bool busy = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...fields(setS),
                if (err != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '$err',
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
            onPressed: busy
                ? null
                : () async {
                    setS(() {
                      busy = true;
                      err = null;
                    });
                    String? e;
                    try {
                      e = await onSave();
                    } on PostgrestException catch (x) {
                      e = x.code == '23505'
                          ? 'Data dengan nilai yang sama sudah ada'
                          : x.message;
                    } catch (x) {
                      e = '$x';
                    }
                    if (e == null) {
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } else {
                      setS(() {
                        busy = false;
                        err = e;
                      });
                    }
                  },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}

class ImageField extends StatefulWidget {
  final String? url;
  final String bucket, folder;
  final ValueChanged<String> onUploaded;
  const ImageField({
    super.key,
    this.url,
    required this.bucket,
    required this.folder,
    required this.onUploaded,
  });
  @override
  State<ImageField> createState() => _ImageFieldState();
}

class _ImageFieldState extends State<ImageField> {
  String? _url, _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _url = widget.url;
  }

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 80,
    );
    if (f == null) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final u = await PartnerRepo.upload(widget.bucket, widget.folder, f);
      if (!mounted) return;
      setState(() => _url = u);
      widget.onUploaded(u);
    } on StorageException catch (e) {
      if (mounted) setState(() => _err = 'Upload gagal: ${e.message}');
    } catch (e) {
      if (mounted) setState(() => _err = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 130,
            color: AppColors.soft,
            child: _url == null || _url!.isEmpty
                ? const Icon(
                    Icons.image_outlined,
                    size: 40,
                    color: AppColors.green,
                  )
                : Image.network(
                    _url!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _busy ? null : _pick,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_outlined, size: 18),
          label: Text(
            _url == null ? 'Pilih gambar (maks 1 MB)' : 'Ganti gambar',
          ),
        ),
        if (_err != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _err!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}
