import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

mixin LiveReload<T extends StatefulWidget> on State<T> {
  List<String> get liveTables;
  void liveRefresh();

  RealtimeChannel? _liveCh;
  Timer? _liveTimer;

  @override
  void initState() {
    super.initState();
    final db = Supabase.instance.client;
    var ch = db.channel('live-${identityHashCode(this)}');
    for (final t in liveTables) {
      ch = ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (_) {
          _liveTimer?.cancel();
          _liveTimer = Timer(const Duration(milliseconds: 500), () {
            if (mounted) liveRefresh();
          });
        },
      );
    }
    _liveCh = ch.subscribe((status, error) {
      debugPrint('[realtime] $liveTables -> $status ${error ?? ''}');
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    final c = _liveCh;
    if (c != null) Supabase.instance.client.removeChannel(c);
    super.dispose();
  }
}
