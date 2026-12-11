import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthFailure implements Exception {
  final String message;
  final bool emailNotRegistered;
  AuthFailure(this.message, {this.emailNotRegistered = false});
}

class AuthProvider extends ChangeNotifier {
  final _client = Supabase.instance.client;
  StreamSubscription<AuthState>? _sub;

  bool loading = true;
  String? role;
  String fullName = '';

  User? get user => _client.auth.currentUser;
  bool get isStaff => role == 'admin' || role == 'partner';

  AuthProvider() {
    _loadProfile();
    _sub = _client.auth.onAuthStateChange.listen((_) => _loadProfile());
  }

  Future<void> _loadProfile() async {
    final u = _client.auth.currentUser;
    if (u == null) {
      role = null;
      fullName = '';
    } else {
      try {
        final r = await _client
            .from('profiles')
            .select('role,is_active,full_name')
            .eq('id', u.id)
            .single();
        if (r['is_active'] == true) {
          role = r['role'];
          fullName = r['full_name'] ?? '';
        } else {
          await _client.auth.signOut();
          return;
        }
      } catch (_) {
        role = null;
      }
    }
    loading = false;
    notifyListeners();
  }

  /// Alur: (1) cek email terdaftar dulu, (2) baru proses password.
  Future<void> signIn(String email, String password) async {
    final mail = email.trim();

    // Langkah 1: cek email SEBELUM password diproses
    bool registered;
    try {
      final res = await _client.rpc(
        'email_registered',
        params: {'p_email': mail},
      );
      registered = res == true;
    } on PostgrestException catch (e) {
      throw AuthFailure('Pengecekan email gagal (${e.code}): ${e.message}');
    } catch (e) {
      throw AuthFailure('Tidak dapat terhubung. Periksa koneksi internetmu.');
    }
    if (!registered) {
      throw AuthFailure(
        'Email ini belum terdaftar. Silakan daftar terlebih dahulu.',
        emailNotRegistered: true,
      );
    }

    // Langkah 2: email ada, baru cek password
    try {
      await _client.auth.signInWithPassword(email: mail, password: password);
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login') || m.contains('invalid_credentials')) {
        throw AuthFailure('Password salah. Silakan coba lagi.');
      }
      if (m.contains('not confirmed')) {
        throw AuthFailure(
          'Email belum dikonfirmasi. Periksa kotak masuk emailmu.',
        );
      }
      if (m.contains('rate limit') || m.contains('too many')) {
        throw AuthFailure(
          'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
        );
      }
      throw AuthFailure('Gagal masuk. Silakan coba lagi.');
    } catch (_) {
      throw AuthFailure('Tidak dapat terhubung. Periksa koneksi internetmu.');
    }
  }

  Future<void> signUp(
    String name,
    String email,
    String phone,
    String password,
  ) async {
    try {
      await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': name.trim(), 'phone': phone.trim()},
      );
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('already registered') || m.contains('already exists')) {
        throw AuthFailure('Email ini sudah terdaftar. Silakan masuk.');
      }
      if (m.contains('password')) {
        throw AuthFailure(
          'Password terlalu lemah. Gunakan minimal 6 karakter.',
        );
      }
      if (m.contains('rate limit')) {
        throw AuthFailure(
          'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
        );
      }
      throw AuthFailure('Gagal mendaftar: ${e.message}');
    }
  }

  Future<void> refreshProfile() => _loadProfile();
  Future<void> signOut() => _client.auth.signOut();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
