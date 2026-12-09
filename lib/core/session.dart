import '../services/trip_sync.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SignOutScope;
import '../services/auth_service.dart';
import 'app_routes.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'app_preferences.dart';

/// Small helpers that run when someone logs in or out.
class Session {
  Session._();

  static AuthService get auth => AuthService(Supabase.instance.client);

  static String dashboard(AppUser user) => switch (user.role) {
    UserRole.passenger => AppRoutes.passenger,
    UserRole.driver => AppRoutes.driver,
    UserRole.administrator => AppRoutes.admin,
  };

  /// Loads this user's own theme and currency.
  static void afterLogin(AppUser user) {
    AppState.instance.currentUser = user;
    AppPreferences.instance.loadForUser(user);
    if (AuthService.enabled) TripSync.instance.refresh();
  }

  /// Logs out and returns the screen to the default look.
  static Future<void> logout() async {
    if (AuthService.enabled) {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    }
    TripSync.instance.reset();
    AppState.instance.logout();
    AppPreferences.instance.resetForGuest();
  }
}