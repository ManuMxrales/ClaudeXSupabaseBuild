import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/identity.dart';
import 'pages/home_page.dart';
import 'widgets/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Config.isSupabaseConfigured) {
    debugPrint(
      'Faltan SUPABASE_URL / SUPABASE_ANON_KEY (ver app/env.example.json)',
    );
  }
  await Supabase.initialize(
    url: Config.isSupabaseConfigured
        ? Config.supabaseUrl
        : 'http://localhost:54321',
    publishableKey: Config.isSupabaseConfigured
        ? Config.supabasePublishableKey
        : 'missing-key',
  );
  Identity.instance = Identity(await SharedPreferences.getInstance());

  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  runApp(const CuadreApp());
}

class CuadreApp extends StatelessWidget {
  const CuadreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cuadre',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomePage(),
    );
  }
}
