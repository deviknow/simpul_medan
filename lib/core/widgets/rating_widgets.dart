import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/helpers.dart';

class Stars extends StatelessWidget {
  final num rating;
  final double size;
  const Stars(this.rating, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          Icons.star,
          size: size,
          color: i <= rating.round()
              ? AppColors.orange
              : const Color(0xFFE0DACF),
        ),
    ],
  );
}

class RatingSummary extends StatelessWidget {
  final double avg;
  final List<Map<String, dynamic>> reviews;
  const RatingSummary({super.key, required this.avg, required this.reviews});

  @override
  Widget build(BuildContext context) {
    final total = reviews.length;
    int n(int s) => reviews.where((r) => r['rating'] == s).length;
    return Row(
      children: [
        Column(
          children: [
            Text(
              total == 0 ? '-' : avg.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: AppColors.green,
              ),
            ),
            Stars(avg, size: 16),
            const SizedBox(height: 4),
            Text(
              '$total ulasan',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            children: [
              for (var s = 5; s >= 1; s--)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Text('$s', style: const TextStyle(fontSize: 12)),
                      const Icon(Icons.star, size: 12, color: AppColors.orange),
                      const SizedBox(width: 6),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : n(s) / total,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                          color: AppColors.orange,
                          backgroundColor: const Color(0xFFEFE8DC),
                        ),
                      ),
                      SizedBox(
                        width: 32,
                        child: Text(
                          '${n(s)}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  final Map<String, dynamic> r;
  const ReviewTile(this.r, {super.key});

  @override
  Widget build(BuildContext context) {
    final name = (r['reviewer_name'] as String?) ?? 'Pengguna';
    final initials = name.trim().isEmpty
        ? '?'
        : name
              .trim()
              .substring(0, name.trim().length >= 2 ? 2 : 1)
              .toUpperCase();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6DFD2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: AppColors.soft,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.green,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
                  ),
                ),
                Stars(r['rating'] as int, size: 12),
                if ((r['comment'] as String?)?.isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      r['comment'],
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                if ((r['photo_url'] as String?)?.isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        r['photo_url'],
                        height: 110,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    tgl(r['created_at']),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
