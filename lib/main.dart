import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/logic/auth_provider.dart';
import 'features/cart/logic/cart_provider.dart';
import 'features/notifications/logic/notif_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Env.assertConfigured();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider(), lazy: false),
        ChangeNotifierProvider(create: (_) => NotifProvider(), lazy: false),
      ],
      child: const SimpulMedanApp(),
    ),
  );
}

class SimpulMedanApp extends StatefulWidget {
  const SimpulMedanApp({super.key});
  @override
  State<SimpulMedanApp> createState() => _SimpulMedanAppState();
}

class _SimpulMedanAppState extends State<SimpulMedanApp> {
  late final _router = buildRouter(context.read<AuthProvider>());

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Simpul Medan',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),

      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      locale: const Locale('id', 'ID'),

      routerConfig: _router,
    );
  }
}
