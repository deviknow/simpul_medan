import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PartnerRepo {
  static final _db = Supabase.instance.client;

  static Future<Map<String, dynamic>?> myStore() => _db
      .from('stores')
      .select(
        'id,name,description,city,address,logo_url,status,review_note,rating_avg,store_social_media(platform,url)',
      )
      .eq('owner_id', _db.auth.currentUser!.id)
      .maybeSingle();

  static Future<List<Map<String, dynamic>>> orders() async {
    final r = await _db.rpc('partner_orders');
    return List<Map<String, dynamic>>.from(r as List);
  }

  static Future<void> updateOrder(
    String id,
    String status, {
    String? courier,
    String? tracking,
  }) async {
    await _db.rpc(
      'update_store_order_status',
      params: {
        'p_id': id,
        'p_status': status,
        'p_courier': courier,
        'p_tracking': tracking,
      },
    );
  }

  /// Upload foto ke bucket, mengembalikan URL publik.
  static Future<String> upload(String bucket, String folder, XFile f) async {
    final bytes = await f.readAsBytes();
    if (bytes.length > 1024 * 1024) {
      throw Exception('Ukuran foto maksimal 1 MB');
    }
    final ext = f.name.contains('.')
        ? f.name.split('.').last.toLowerCase()
        : 'jpg';
    final ct = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
        ? 'image/webp'
        : 'image/jpeg';
    final path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _db.storage
        .from(bucket)
        .uploadBinary(path, bytes, fileOptions: FileOptions(contentType: ct));
    return _db.storage.from(bucket).getPublicUrl(path);
  }
}
