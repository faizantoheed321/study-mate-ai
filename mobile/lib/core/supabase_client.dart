/// Phase 1 Supabase placeholder.
/// Phase 2 wires real Supabase URL / anon key via --dart-define and Google OAuth.
class AppSupabase {
  static const bool isConfigured = false;

  static Future<void> initPlaceholder() async {
    // No-op during Phase 1 local UI preview.
  }
}
