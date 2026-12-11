/// Configuración que llega por `--dart-define-from-file=env.json` (ver `env.example.json`).
/// Son las mismas llaves públicas que usa la web; la API key de Claude nunca va aquí.
class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// La web pública: el QR y el link apuntan aquí para que tus amigos entren sin instalar nada.
  static const webUrl = String.fromEnvironment(
    'WEB_URL',
    defaultValue: 'https://cuadre-kohl.vercel.app',
  );

  static bool get isSupabaseConfigured => supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static String billUrl(String code) => '$webUrl/t/$code';
}
