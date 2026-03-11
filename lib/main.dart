import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'services/insforge_client.dart';
import 'services/insforge_auth_service.dart';
import 'services/insforge_user_service.dart';
import 'services/insforge_workout_service.dart';
import 'services/auth_service.dart';
import 'services/user_service.dart';
import 'services/workout_tracker_service.dart';
import 'theme/app_theme.dart';
import 'navigation/app_routes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar formateo de fechas para español
  await initializeDateFormatting('es_ES', null);

  // Inicializar SharedPreferences
  final prefs = await SharedPreferences.getInstance();

  // Configurar preferencias en AppRoutes
  AppRoutes.setPrefs(prefs);

  runApp(VivofitApp(prefs: prefs));
}

class VivofitApp extends StatelessWidget {
  final SharedPreferences prefs;

  const VivofitApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Servicios legacy
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => UserService()),
        Provider<WorkoutTrackerService>(
          create: (_) => WorkoutTrackerService(prefs),
        ),

        // Servicios InsForge
        Provider<InsForgeClient>(create: (_) => InsForgeClient()),

        ChangeNotifierProxyProvider<InsForgeClient, InsForgeAuthService>(
          create: (context) =>
              InsForgeAuthService(context.read<InsForgeClient>()),
          update: (context, client, auth) =>
              auth ?? InsForgeAuthService(client),
        ),

        ChangeNotifierProxyProvider<InsForgeClient, InsForgeUserService>(
          create: (context) =>
              InsForgeUserService(context.read<InsForgeClient>()),
          update: (context, client, user) =>
              user ?? InsForgeUserService(client),
        ),

        ChangeNotifierProxyProvider<InsForgeClient, InsForgeWorkoutService>(
          create: (context) =>
              InsForgeWorkoutService(context.read<InsForgeClient>()),
          update: (context, client, workout) =>
              workout ?? InsForgeWorkoutService(client),
        ),
      ],
      child: MaterialApp.router(
        title: 'Vivofit',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        routerConfig: AppRoutes.router,
        locale: const Locale('es', 'VE'),
      ),
    );
  }
}
