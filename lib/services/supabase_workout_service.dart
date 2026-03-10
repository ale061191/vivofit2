import 'package:flutter/foundation.dart';
import 'package:vivofit/config/insforge_config.dart';
import 'package:vivofit/models/workout_session.dart';
import 'package:vivofit/services/insforge_client.dart';

/// Servicio de gestión de entrenamientos con InsForge
/// Registra sesiones de workout y calcula estadísticas
class SupabaseWorkoutService extends ChangeNotifier {
  final InsForgeClient _client = InsForgeClient.instance;

  /// Registrar nueva sesión de entrenamiento
  Future<bool> logWorkoutSession({
    required String programId,
    required String routineId,
    required int durationMinutes,
    required int caloriesBurned,
    List<String> exercisesCompleted = const [],
    String? notes,
  }) async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) return false;

      await _client.createRecords(InsForgeConfig.workoutSessionsTable, [
        {
          'userId': userId,
          'programId': programId,
          'routineId': routineId,
          'durationMinutes': durationMinutes,
          'caloriesBurned': caloriesBurned,
          'exercisesCompleted': exercisesCompleted.length,
          'notes': notes ?? '',
          'completedAt': DateTime.now().toIso8601String(),
        }
      ]);

      // Actualizar total de calorías en el historial de IMC más reciente
      await _updateTotalCalories(caloriesBurned);

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error al registrar sesión de entrenamiento: $e');
      return false;
    }
  }

  /// Obtener sesiones de entrenamiento por rango de fechas
  Future<List<WorkoutSession>> getWorkoutSessions({
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
  }) async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) return [];

      final filters = <String, String>{'userId': 'eq.$userId'};

      if (startDate != null) {
        filters['completedAt'] = 'gte.${startDate.toIso8601String()}';
      }
      if (endDate != null) {
        // If startDate filter already set, we can't add a second completedAt filter
        // using simple map — use order + limit workaround; for now just add endDate
        // only if startDate is not set to avoid key collision
        if (!filters.containsKey('completedAt')) {
          filters['completedAt'] = 'lte.${endDate.toIso8601String()}';
        }
      }

      final records = await _client.queryRecords(
        InsForgeConfig.workoutSessionsTable,
        filters: filters,
        order: 'completedAt.desc',
        limit: limit,
      );

      return records.map(_workoutSessionFromData).toList();
    } catch (e) {
      debugPrint('Error al obtener sesiones de entrenamiento: $e');
      return [];
    }
  }

  /// Obtener estadísticas de entrenamientos
  Future<Map<String, dynamic>> getWorkoutStats({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final sessions = await getWorkoutSessions(
        startDate: startDate,
        endDate: endDate,
      );

      if (sessions.isEmpty) {
        return {
          'totalSessions': 0,
          'totalMinutes': 0,
          'totalCalories': 0,
          'averageCaloriesPerSession': 0.0,
        };
      }

      final totalSessions = sessions.length;
      final totalMinutes =
          sessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);
      final totalCalories =
          sessions.fold<int>(0, (sum, s) => sum + s.caloriesBurned);

      return {
        'totalSessions': totalSessions,
        'totalMinutes': totalMinutes,
        'totalCalories': totalCalories,
        'averageCaloriesPerSession':
            totalSessions > 0 ? totalCalories / totalSessions : 0.0,
      };
    } catch (e) {
      debugPrint('Error al obtener estadísticas de entrenamientos: $e');
      return {
        'totalSessions': 0,
        'totalMinutes': 0,
        'totalCalories': 0,
        'averageCaloriesPerSession': 0.0,
      };
    }
  }

  /// Obtener sesiones agrupadas por fecha
  Future<Map<DateTime, List<WorkoutSession>>> getWorkoutsByDate({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final sessions = await getWorkoutSessions(
        startDate: startDate,
        endDate: endDate,
      );

      final Map<DateTime, List<WorkoutSession>> groupedSessions = {};

      for (var session in sessions) {
        final date = DateTime(
          session.completedAt.year,
          session.completedAt.month,
          session.completedAt.day,
        );

        groupedSessions.putIfAbsent(date, () => []).add(session);
      }

      return groupedSessions;
    } catch (e) {
      debugPrint('Error al agrupar sesiones por fecha: $e');
      return {};
    }
  }

  /// Actualizar total de calorías en el historial de IMC
  Future<void> _updateTotalCalories(int caloriesBurned) async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) return;

      final bmiHistory = await _client.queryRecords(
        InsForgeConfig.bmiHistoryTable,
        filters: {'userId': 'eq.$userId'},
        order: 'recordedAt.desc',
        limit: 1,
      );

      if (bmiHistory.isEmpty) return;

      final latestBMI = bmiHistory.first;
      final currentTotal =
          (latestBMI['totalCaloriesBurned'] as num?)?.toInt() ??
              (latestBMI['total_calories_burned'] as num?)?.toInt() ??
              0;

      final id = latestBMI['id'] as String;

      await _client.updateRecords(
        InsForgeConfig.bmiHistoryTable,
        {'totalCaloriesBurned': currentTotal + caloriesBurned},
        filters: {'id': 'eq.$id'},
      );
    } catch (e) {
      debugPrint('Error al actualizar total de calorías: $e');
    }
  }

  /// Obtener todas las sesiones de entrenamiento del usuario
  Future<List<WorkoutSession>> getAllSessions() async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) return [];

      final records = await _client.queryRecords(
        InsForgeConfig.workoutSessionsTable,
        filters: {'userId': 'eq.$userId'},
        order: 'completedAt.desc',
      );

      return records.map(_workoutSessionFromData).toList();
    } catch (e) {
      debugPrint('Error al obtener todas las sesiones: $e');
      return [];
    }
  }

  /// Obtener total de calorías quemadas del usuario
  Future<double> getTotalCaloriesBurned(String userId) async {
    try {
      final stats = await getWorkoutStats();
      return (stats['totalCalories'] as num).toDouble();
    } catch (e) {
      debugPrint('Error al obtener total de calorías: $e');
      return 0.0;
    }
  }

  /// Obtener estadísticas rápidas para el HomeScreen
  Future<Map<String, dynamic>> getQuickStats(String userId) async {
    try {
      final allSessions = await getAllSessions();
      final totalWorkouts = allSessions.length;
      final totalMinutes =
          allSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);
      final totalCalories =
          allSessions.fold<int>(0, (sum, s) => sum + s.caloriesBurned);

      final streaks = _calculateStreaks(allSessions);
      final currentStreak = streaks['current'] ?? 0;

      return {
        'currentStreak': currentStreak,
        'totalWorkouts': totalWorkouts,
        'totalMinutes': totalMinutes,
        'totalCalories': totalCalories,
      };
    } catch (e) {
      debugPrint('Error al obtener quick stats: $e');
      return {
        'currentStreak': 0,
        'totalWorkouts': 0,
        'totalMinutes': 0,
        'totalCalories': 0,
      };
    }
  }

  /// Generar analítica para un rango de fechas
  Future<Map<String, dynamic>> generateAnalytics(
    String userId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final sessions = await getWorkoutSessions(
        startDate: startDate,
        endDate: endDate,
      );

      final stats = await getWorkoutStats(
        startDate: startDate,
        endDate: endDate,
      );

      final allSessions = await getAllSessions();
      final streaks = _calculateStreaks(allSessions);
      final dailyActivities =
          _calculateDailyActivities(sessions, startDate, endDate);

      final workoutsByRoutine = <String, int>{};
      for (var session in sessions) {
        workoutsByRoutine[session.routineId] =
            (workoutsByRoutine[session.routineId] ?? 0) + 1;
      }

      final daysDiff = endDate.difference(startDate).inDays + 1;
      final weeks = daysDiff / 7.0;
      final avgPerWeek =
          weeks > 0 ? (stats['totalSessions'] as int) / weeks : 0.0;

      return {
        'totalWorkouts': stats['totalSessions'],
        'totalMinutes': stats['totalMinutes'],
        'totalCalories': stats['totalCalories'],
        'currentStreak': streaks['current'],
        'longestStreak': streaks['longest'],
        'averageWorkoutsPerWeek': avgPerWeek,
        'dailyActivities': dailyActivities,
        'workoutsByRoutine': workoutsByRoutine,
        'workoutsByProgram': <String, int>{},
      };
    } catch (e) {
      debugPrint('Error al generar analítica: $e');
      return {
        'totalWorkouts': 0,
        'totalMinutes': 0,
        'totalCalories': 0,
        'currentStreak': 0,
        'longestStreak': 0,
        'averageWorkoutsPerWeek': 0.0,
        'dailyActivities': [],
        'workoutsByRoutine': {},
        'workoutsByProgram': {},
      };
    }
  }

  /// Calcular rachas de entrenamiento
  Map<String, int> _calculateStreaks(List<WorkoutSession> sessions) {
    if (sessions.isEmpty) return {'current': 0, 'longest': 0};

    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    final workoutDays = sortedSessions
        .map((s) => DateTime(
            s.completedAt.year, s.completedAt.month, s.completedAt.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    int currentStreak = 0;
    int longestStreak = 0;
    int tempStreak = 0;

    final todayDate = DateTime.now();
    final today = DateTime(todayDate.year, todayDate.month, todayDate.day);

    for (int i = 0; i < workoutDays.length; i++) {
      if (i == 0) {
        final daysDiff = today.difference(workoutDays[i]).inDays;
        if (daysDiff <= 1) {
          currentStreak = 1;
          tempStreak = 1;
        }
      } else {
        final daysDiff =
            workoutDays[i - 1].difference(workoutDays[i]).inDays;
        if (daysDiff == 1) {
          tempStreak++;
          if (currentStreak > 0) currentStreak++;
        } else {
          if (tempStreak > longestStreak) longestStreak = tempStreak;
          tempStreak = 1;
          if (currentStreak > 0) currentStreak = 0;
        }
      }
    }

    if (tempStreak > longestStreak) longestStreak = tempStreak;
    if (currentStreak > longestStreak) longestStreak = currentStreak;

    return {'current': currentStreak, 'longest': longestStreak};
  }

  /// Calcular actividad diaria
  List<Map<String, dynamic>> _calculateDailyActivities(
    List<WorkoutSession> sessions,
    DateTime startDate,
    DateTime endDate,
  ) {
    final activities = <Map<String, dynamic>>[];
    final daysDiff = endDate.difference(startDate).inDays + 1;

    final sessionsByDate = <DateTime, List<WorkoutSession>>{};
    for (var session in sessions) {
      final date = DateTime(
        session.completedAt.year,
        session.completedAt.month,
        session.completedAt.day,
      );
      sessionsByDate.putIfAbsent(date, () => []).add(session);
    }

    for (int i = 0; i < daysDiff; i++) {
      final date = startDate.add(Duration(days: i));
      final dateKey = DateTime(date.year, date.month, date.day);
      final daySessions = sessionsByDate[dateKey] ?? [];

      activities.add({
        'date': dateKey,
        'workoutsCompleted': daySessions.length,
        'caloriesBurned':
            daySessions.fold<int>(0, (sum, s) => sum + s.caloriesBurned),
      });
    }

    return activities;
  }

  /// Convertir datos de InsForge a modelo WorkoutSession
  /// InsForge devuelve campos en camelCase
  WorkoutSession _workoutSessionFromData(Map<String, dynamic> data) {
    return WorkoutSession(
      id: (data['id'] as String?) ?? '',
      userId: (data['userId'] as String?) ?? (data['user_id'] as String?) ?? '',
      programId:
          (data['programId'] as String?) ?? (data['program_id'] as String?) ?? '',
      routineId:
          (data['routineId'] as String?) ?? (data['routine_id'] as String?) ?? '',
      completedAt: DateTime.parse(
          (data['completedAt'] as String?) ??
              (data['completed_at'] as String?) ??
              DateTime.now().toIso8601String()),
      durationMinutes: (data['durationMinutes'] as num?)?.toInt() ??
          (data['duration_minutes'] as num?)?.toInt() ??
          0,
      caloriesBurned: (data['caloriesBurned'] as num?)?.toInt() ??
          (data['calories_burned'] as num?)?.toInt() ??
          0,
      exercisesCompleted: [],
      notes: (data['notes'] as String?) ?? '',
    );
  }
}
