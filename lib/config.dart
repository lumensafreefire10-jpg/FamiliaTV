class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const dominioLogin = String.fromEnvironment(
    'DOMINIO_LOGIN',
    defaultValue: 'familiatv.app',
  );
  static final actualizacionesUrl = Uri.https(
    'raw.githubusercontent.com',
    '/lumensafreefire10-jpg/FamiliaTV/main/updates.json',
  );
}
