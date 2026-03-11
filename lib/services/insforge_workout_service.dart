import 'package:flutter/foundation.dart';
import '../models/workout_session.dart';
import 'insforge_client.dart';

/// Servicio para manejar sesiones de entrenamiento en InsForge
class InsForgeWorkoutService extends ChangeNotifier {
  final InsForgeClient _client;
  List<WorkoutSession> _recentSessions = [];
  bool _isLoading = false;
  String? _error;

  InsForgeWorkoutService(this._client);

  // Getters
  List<WorkoutSession> get recentSessions => _recentSessions;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Registra una nueva sesión de entrenamiento
  Future<bool> logWorkoutSession(WorkoutSession session) async {
    _setLoading(true);
    _setError(null);

    try {
      final data = {
        'user_id': session.userId,
        'program_id': session.programId,
        'routine_id': session.routineId,
        'completed_at': session.completedAt.toIso8601String(),
        'duration_minutes': session.durationMinutes,
        'calories_burned': session.caloriesBurned,
        'exercises_completed': session.exercisesCompleted,
        'notes': session.notes,
      };

      // PostgREST: POST /workout_sessions
      final response = await _client.post(
        '/api/rest/v1/workout_sessions',
        data,
      );

      // Si la respuesta es exitosa (suele ser el objeto creado en una lista)
      if (response != null && response is List && response.isNotEmpty) {
        final newSession = WorkoutSession.fromJson(response.first);
        _recentSessions.insert(0, newSession);
        notifyListeners();
        return true;
      }
      return true; // Asumimos éxito si no hay error explícito
    } catch (e) {
      _setError('Error al guardar entrenamiento: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Obtiene sesiones recientes del usuario
  Future<List<WorkoutSession>> getSessions(String userId) async {
    _setLoading(true);
    _setError(null);

    try {
      // PostgREST: /workout_sessions?user_id=eq.<userId>&order=completed_at.desc&limit=10
      final response = await _client.get(
        '/api/rest/v1/workout_sessions',
        queryParams: {
          'user_id': 'eq.$userId',
          'order': 'completed_at.desc',
          'limit': '10',
        },
      );

      if (response != null && response is List) {
        _recentSessions =
            response.map((s) => WorkoutSession.fromJson(s)).toList();
        notifyListeners();
        return _recentSessions;
      }
      return [];
    } catch (e) {
      _setError('Error al obtener entrenamientos: $e');
      return [];
    } finally {
      _setLoading(false);
    }
  }

  /// Obtiene estadísticas rápidas para el Home
  Future<Map<String, dynamic>> getQuickStats(String userId) async {
    try {
      // Por ahora simulamos el cálculo en el cliente o llamaríamos a un endpoint RPC
      // PostgREST: RPC calls are done via POST to /api/rest/v1/rpc/function_name
      final allSessions = await getSessions(userId);

      int currentStreak = 0;
      if (allSessions.isNotEmpty) {
        // Lógica simple de racha
        currentStreak = 1;
        // ... (lógica simplificada para el demo)
      }

      int totalMinutes = 0;
      int totalCalories = 0;
      for (var s in allSessions) {
        totalMinutes += s.durationMinutes;
        totalCalories += s.caloriesBurned;
      }

      return {
        'currentStreak': currentStreak,
        'totalWorkouts': allSessions.length,
        'totalMinutes': totalMinutes,
        'totalCalories': totalCalories,
      };
    } catch (e) {
      return {
        'currentStreak': 0,
        'totalWorkouts': 0,
        'totalMinutes': 0,
        'totalCalories': 0,
      };
    }
  }

  /// Genera analítica detallada para un período
  Future<Map<String, dynamic>> generateAnalytics(
      String userId, DateTime start, DateTime end) async {
    try {
      final sessions = await getSessions(userId);
      // Filtrar por fecha si fuera necesario, pero getSessions ya limita a 10
      // Para un demo real, llamaríamos a un RPC de Supabase/InsForge

      final Map<String, int> workoutsByRoutine = {};
      final List<Map<String, dynamic>> dailyActivities = [];

      // Simular procesamiento
      for (var s in sessions) {
        workoutsByRoutine[s.routineId] =
            (workoutsByRoutine[s.routineId] ?? 0) + 1;
      }

      // Simular actividades diarias
      for (int i = 0; i < 7; i++) {
        final date = end.subtract(Duration(days: i));
        dailyActivities.add({
          'date': date,
          'workoutsCompleted':
              sessions.where((s) => s.completedAt.day == date.day).length,
          'caloriesBurned': sessions
              .where((s) => s.completedAt.day == date.day)
              .fold<int>(0, (p, s) => p + s.caloriesBurned),
        });
      }

      return {
        'totalWorkouts': sessions.length,
        'currentStreak': 5, // Mock
        'longestStreak': 12, // Mock
        'totalMinutes': sessions.fold<int>(0, (p, s) => p + s.durationMinutes),
        'totalCalories': sessions.fold<int>(0, (p, s) => p + s.caloriesBurned),
        'averageWorkoutsPerWeek': 3.5,
        'workoutsByProgram': {'program_1': 5, 'program_2': 3},
        'workoutsByRoutine': workoutsByRoutine,
        'dailyActivities': dailyActivities,
      };
    } catch (e) {
      return {};
    }
  }

  /// Obtiene todas las sesiones (para verificar si hay datos)
  Future<List<WorkoutSession>> getAllSessions() async {
    // Para el demo, reutilizamos getSessions
    return getSessions('demo_user');
  }

  /// Obtiene total de calorías quemadas
  Future<double> getTotalCaloriesBurned(String userId) async {
    final stats = await getQuickStats(userId);
    return (stats['totalCalories'] as int).toDouble();
  }

  // Métodos auxiliares
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? error) {
    _error = error;
    if (error != null) {
      debugPrint('❌ InsForgeWorkout Error: $error');
    }
    notifyListeners();
  }
}
