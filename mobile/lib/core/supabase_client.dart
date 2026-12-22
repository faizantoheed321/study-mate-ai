import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase initializer using public client credentials (protected by RLS).
/// Override at build/run time with:
/// --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class AppSupabase {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://sclcmgmasdudnnwkjzek.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_f3mzIwGBc4RpyoGZkDi7tA_WqOWKnfn',
  );

  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser => _initialized ? client.auth.currentUser : null;
  static bool get isInitialized => _initialized;
}
