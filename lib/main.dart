import 'services/trip_sync.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_preferences.dart';
import 'core/app_router.dart';
import 'core/app_routes.dart';
import 'core/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, anonKey: key);
    TripSync.instance.start();
  }

  runApp(const SaloneTransportHubApp());
}

class SaloneTransportHubApp extends StatelessWidget {
  const SaloneTransportHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'Salone Transport Hub',
          scaffoldMessengerKey: TripSync.instance.messages,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(),
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRouter.generate,
          builder: (context, child) {
            return MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.25,
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}