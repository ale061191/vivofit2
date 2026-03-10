/// Configuración de InsForge backend
class InsForgeConfig {
  InsForgeConfig._();

  // ─── Conexión ─────────────────────────────────────────────────────────────
  static const String baseUrl = 'https://86pshrt5.us-east.insforge.app';

  /// Anon key JWT (para requests sin sesión de usuario)
  static const String anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3OC0xMjM0LTU2NzgtOTBhYi1jZGVmMTIzNDU2NzgiLCJlbWFpbCI6ImFub25AaW5zZm9yZ2UuY29tIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzMxMDk4Mzh9.dIAhFni4cE39INi6F1J8u8lj5fs19QEznqfIEzD1q1k';

  // ─── Tablas ───────────────────────────────────────────────────────────────
  static const String usersTable = 'users';
  static const String workoutSessionsTable = 'workout_sessions';
  static const String nutritionalAnalysesTable = 'nutritional_analyses';
  static const String bmiHistoryTable = 'bmi_history';
  static const String membershipsTable = 'memberships';

  // ─── Buckets de Storage ───────────────────────────────────────────────────
  static const String profilePhotosBucket = 'profile-photos';
  static const String foodPhotosBucket = 'food-photos';
}
