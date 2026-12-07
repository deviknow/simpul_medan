import 'package:flutter/material.dart';

String orderStatusLabel(String s) => switch (s) {
  'menunggu_pembayaran' => 'Menunggu Pembayaran',
  'dibayar' => 'Dibayar',
  'diproses' => 'Diproses',
  'selesai' => 'Selesai',
  'dibatalkan' => 'Dibatalkan',
  'kedaluwarsa' => 'Kedaluwarsa',
  _ => s,
};

Color orderStatusColor(String s) => switch (s) {
  'selesai' => const Color(0xFF14785A),
  'dibatalkan' || 'kedaluwarsa' => Colors.red,
  'menunggu_pembayaran' => const Color(0xFFC8643A),
  _ => const Color(0xFF1A4331),
};

String storeOrderLabel(String mode, String s) {
  if (mode == 'hamper_supply') {
    return switch (s) {
      'menunggu' => 'Menunggu toko menyiapkan',
      'disiapkan' => 'Sedang disiapkan toko',
      'diserahkan' => 'Diserahkan ke Admin',
      'diterima_admin' => 'Diterima Admin',
      _ => s,
    };
  }
  return switch (s) {
    'menunggu' => 'Menunggu diproses toko',
    'disiapkan' => 'Sedang disiapkan',
    'dikirim' => 'Sedang dikirim',
    'selesai' => 'Diterima',
    _ => s,
  };
}

String hamperLabel(String s) => switch (s) {
  'menunggu_produk' => 'Menunggu produk dari toko',
  'produk_lengkap' => 'Produk lengkap, menunggu dikemas',
  'dikemas' => 'Sedang dikemas Admin',
  'dikirim' => 'Sedang dikirim',
  'diterima' => 'Diterima',
  _ => s,
};
