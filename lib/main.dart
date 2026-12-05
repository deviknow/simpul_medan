import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Env.assertConfigured();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    anonKey: Env.supabaseAnonKey,
  );
  runApp(const ConnectionTestApp());
}

class ConnectionTestApp extends StatelessWidget {
  const ConnectionTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Tes Koneksi Supabase')),
        body: FutureBuilder<String>(
          future: _check(),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(snap.data ?? 'Tidak ada hasil',
                    textAlign: TextAlign.center),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<String> _check() async {
    try {
      await Supabase.instance.client.from('tes_koneksi').select().limit(1);
      return 'Terhubung. Query berhasil.';
    } on PostgrestException catch (e) {
      return 'Terhubung ke Supabase (server merespons).\n'
          'Kode: ${e.code}\n${e.message}';
    } catch (e) {
      return 'GAGAL terhubung:\n$e';
    }
  }
}