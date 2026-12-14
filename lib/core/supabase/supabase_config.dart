import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Initialises the Supabase client.
///
/// Priority:
/// 1. Reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `--dart-define` (recommended for CI/release builds).
/// 2. Falls back to the project's public/publishable client credentials so the app
///    opens directly to Login without prompting end users.
///
/// Security Note:
/// Only the Supabase publishable/anon key is allowed in client code. All table
/// access is enforced by PostgreSQL Row Level Security (RLS), and privileged
/// operations run inside authenticated Supabase Edge Functions.
class SupabaseConfig {
  SupabaseConfig._();

  // Public Supabase client defaults (protected by RLS)
  static const String _defaultUrl = 'https://cnwcambhldsmvpuwgcqj.supabase.co';
  static const String _defaultAnonKey =
      'sb_publishable_IlAsVPCWoKdFl-Xc5RxaYA_SvftODPl';

  static String? _url;
  static String? _anonKey;
  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;

  /// Active Supabase project URL.
  static String get url {
    if (_url != null && _url!.isNotEmpty) return _url!;
    const envUrl = String.fromEnvironment('SUPABASE_URL');
    return envUrl.isNotEmpty ? envUrl : _defaultUrl;
  }

  /// Active Supabase Anon / Publishable API key.
  static String get anonKey {
    if (_anonKey != null && _anonKey!.isNotEmpty) return _anonKey!;
    const envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    return envAnonKey.isNotEmpty ? envAnonKey : _defaultAnonKey;
  }

  /// Call once in `main()` before `runApp()`.
  static Future<void> init() async {
    const envUrl = String.fromEnvironment('SUPABASE_URL');
    const envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    final resolvedUrl = envUrl.trim().isNotEmpty ? envUrl.trim() : _defaultUrl;
    final resolvedKey =
        envAnonKey.trim().isNotEmpty ? envAnonKey.trim() : _defaultAnonKey;

    await initializeWith(url: resolvedUrl, anonKey: resolvedKey);
  }

  /// Initializes the Supabase client with explicit credentials.
  static Future<void> initializeWith({
    required String url,
    required String anonKey,
  }) async {
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanKey = anonKey.trim();

    if (cleanUrl.isEmpty || cleanKey.isEmpty) {
      throw ArgumentError('Both Supabase URL and API key are required.');
    }

    if (_isInitialized) {
      await Supabase.instance.dispose();
      _isInitialized = false;
    }

    if (kDebugMode) {
      debugPrint('Initializing Supabase URL: $cleanUrl');
      debugPrint('Supabase API Key length: ${cleanKey.length}');
    }

    await Supabase.initialize(url: cleanUrl, anonKey: cleanKey);
    _url = cleanUrl;
    _anonKey = cleanKey;
    _isInitialized = true;
  }

  /// Shorthand for the global Supabase client.
  static SupabaseClient get client => Supabase.instance.client;
}
