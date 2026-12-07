import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/rating_widgets.dart';

class ProductReviewsPage extends StatefulWidget {
  final String id;
  const ProductReviewsPage({super.key, required this.id});
  @override
  State<ProductReviewsPage> createState() => _ProductReviewsPageState();
}

class _ProductReviewsPageState extends State<ProductReviewsPage> {
  final _db = Supabase.instance.client;
  late final Future<List<dynamic>> _future = _load();

  Future<List<dynamic>> _load() async {
    final p = await _db
        .from('products')
        .select('name,rating_avg,stores(name)')
        .eq('id', widget.id)
        .single();
    final r = await _db
        .from('reviews')
        .select('reviewer_name,rating,comment,created_at')
        .eq('product_id', widget.id)
        .order('created_at', ascending: false);
    return [p, List<Map<String, dynamic>>.from(r)];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ulasan Produk')),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError)
            return const Center(child: Text('Gagal memuat ulasan'));
          final p = snap.data![0] as Map<String, dynamic>;
          final reviews = snap.data![1] as List<Map<String, dynamic>>;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['name'],
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    Text(
                      p['stores']?['name'] ?? '',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: RatingSummary(
                  avg: (p['rating_avg'] as num).toDouble(),
                  reviews: reviews,
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(0, 20, 0, 10),
                child: Text(
                  'Semua Ulasan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ),
              if (reviews.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Belum ada ulasan')),
                ),
              for (final r in reviews) ReviewTile(r),
            ],
          );
        },
      ),
    );
  }
}
