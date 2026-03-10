import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vivofit/navigation/app_routes.dart';
import 'package:vivofit/services/auth_service.dart';
import 'package:vivofit/services/user_service.dart';
import 'package:vivofit/services/workout_tracker_service.dart';
import 'package:vivofit/services/insforge_client.dart';
import 'package:vivofit/services/supabase_auth_service.dart';
import 'package:vivofit/services/supabase_user_service.dart';
import 'package:vivofit/services/supabase_workout_service.dart';
import 'package:vivofit/theme/app_theme.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar formateo de fechas para español
  await initializeDateFormatting('es_ES', null);

  // Inicializar InsForge (restaura sesión guardada)
  await InsForgeClient.instance.initialize();

  // Inicializar SharedPreferences para onboarding
  final prefs = await SharedPreferences.getInstance();

  // Configurar preferencias en AppRoutes para manejo de onboarding
  AppRoutes.setPrefs(prefs);

  runApp(VivofitApp(prefs: prefs));
}

/// Aplicación principal Vivofit
/// Implementa Provider para gestión de estado global
class VivofitApp extends StatelessWidget {
  final SharedPreferences prefs;

  const VivofitApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Servicios legacy (mantenidos para compatibilidad con pantallas no migradas)
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => UserService()),
        Provider<WorkoutTrackerService>(
          create: (_) => WorkoutTrackerService(prefs),
        ),

        // Servicios InsForge
        ChangeNotifierProvider(create: (_) => SupabaseAuthService()),
        ChangeNotifierProvider(create: (_) => SupabaseUserService()),
        ChangeNotifierProvider(create: (_) => SupabaseWorkoutService()),
      ],
      child: MaterialApp.router(
        title: 'Vivofit',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        routerConfig: AppRoutes.router,
        locale: const Locale('es', 'VE'), // Configurado para Venezuela
      ),
    );
  }
}
