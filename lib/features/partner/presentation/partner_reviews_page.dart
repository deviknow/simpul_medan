import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/rating_widgets.dart';
import '../data/partner_repo.dart';

class PartnerReviewsPage extends StatefulWidget {
  const PartnerReviewsPage({super.key});
  @override
  State<PartnerReviewsPage> createState() => _PartnerReviewsPageState();
}

class _PartnerReviewsPageState extends State<PartnerReviewsPage> {
  late final Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final s = await PartnerRepo.myStore();
    if (s == null) return [];
    final r = await Supabase.instance.client
        .from('reviews')
        .select('reviewer_name,rating,comment,created_at,products(name)')
        .eq('store_id', s['id'])
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(r);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError)
          return Center(child: Text('Gagal memuat\n${snap.error}'));
        final list = snap.data!;
        if (list.isEmpty) return const Center(child: Text('Belum ada ulasan'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Produk: ${list[i]['products']?['name'] ?? '-'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
              ),
              ReviewTile(list[i]),
            ],
          ),
        );
      },
    );
  }
}
