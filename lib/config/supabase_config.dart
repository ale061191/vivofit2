import 'api_keys.dart';

/// Configuración heredada — reemplazada por InsForgeConfig
/// Mantenida por compatibilidad con referencias externas (si las hubiera)
class SupabaseConfig {
  /// URL del backend InsForge (desde api_keys.dart)
  static String get supabaseUrl => ApiKeys.insforgeBaseUrl;

  /// Anon Key (desde api_keys.dart)
  static String get supabaseAnonKey => ApiKeys.insforgeAnonKey;

  // Nombres de tablas
  static const String usersTable = 'users';
  static const String workoutSessionsTable = 'workout_sessions';
  static const String nutritionalAnalysesTable = 'nutritional_analyses';
  static const String bmiHistoryTable = 'bmi_history';
  static const String membershipsTable = 'memberships';

  // Storage buckets
  static const String profilePhotosBucket = 'profile-photos';
  static const String foodPhotosBucket = 'food-photos';
}
