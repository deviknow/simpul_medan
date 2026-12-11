import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotifProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  RealtimeChannel? _ch;
  StreamSubscription<AuthState>? _sub;
  String? _uid;

  int get unread =>
      items.where((n) => n['is_read'] == false && n['user_id'] != null).length;

  NotifProvider() {
    _sub = _db.auth.onAuthStateChange.listen((_) {
      if (_db.auth.currentUser?.id != _uid) _reset();
    });
    _reset();
  }

  Future<void> _reset() async {
    final old = _ch;
    _ch = null;
    if (old != null) await _db.removeChannel(old);
    _uid = _db.auth.currentUser?.id;
    if (_uid == null) {
      items = [];
      loading = false;
      notifyListeners();
      return;
    }
    _ch = _db
        .channel('notif-$_uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          callback: (_) => refresh(),
        )
        .subscribe();
    await refresh();
  }

  Future<void> refresh() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final d = await _db
          .from('notifications')
          .select('id,type,title,body,ref_order_id,is_read,created_at,user_id')
          .or('user_id.eq.$uid,user_id.is.null')
          .order('created_at', ascending: false)
          .limit(100);
      items = List<Map<String, dynamic>>.from(d);
      error = null;
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> markRead(Map<String, dynamic> n) async {
    if (n['is_read'] == true || n['user_id'] == null) return;
    n['is_read'] = true;
    notifyListeners();
    try {
      await _db
          .from('notifications')
          .update({'is_read': true})
          .eq('id', n['id']);
    } catch (_) {
      await refresh();
    }
  }

  Future<void> markAllRead() async {
    final uid = _uid;
    if (uid == null) return;
    for (final n in items) {
      if (n['user_id'] != null) n['is_read'] = true;
    }
    notifyListeners();
    try {
      await _db
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
    } catch (_) {
      await refresh();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    final c = _ch;
    if (c != null) _db.removeChannel(c);
    super.dispose();
  }
}
