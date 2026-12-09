import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

/// Signs in with Supabase and loads the profile used by the role dashboards.
class AuthService {
  AuthService(this.client);

  final SupabaseClient client;

  static const enabled = String.fromEnvironment('SUPABASE_URL') != '' &&
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY') != '';

  Future<AppUser?> restore() async {
    final session = client.auth.currentSession;
    if (session == null) return null;
    if (session.isExpired) await client.auth.refreshSession();
    final id = client.auth.currentUser?.id;
    return id == null ? null : _loadProfile(id);
  }

  Future<AppUser> signIn(String email, String password) async {
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final id = response.user?.id;
    if (id == null) {
      throw const AuthException('Sign-in did not return a user.');
    }
    return _profileForSession(id);
  }

  Future<AppUser?> registerAccount({
    required String email,
    required String password,
    required String username,
    required String name,
    required String phone,
    String? driverType,
    String? vehicle,
    String? plate,
  }) async {
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'username': username.trim().toLowerCase(),
        'full_name': name.trim(),
        'phone': phone,
        'role': 'passenger',
        if (driverType != null) ...{
          'apply_as_driver': true,
          'driver_type': driverType,
          'vehicle_description': vehicle?.trim(),
          'plate_number': plate?.trim().toUpperCase(),
        },
      },
    );
    final session = response.session;
    if (session == null) return null;
    return _profileForSession(session.user.id);
  }

  Future<AppUser> _profileForSession(String id) async {
    try {
      return await _loadProfile(id);
    } catch (_) {
      await client.auth.signOut(scope: SignOutScope.local);
      rethrow;
    }
  }

  Future<AppUser> _loadProfile(String id) async {
    final profile = await client.from('profiles').select(
      'username, full_name, phone, role, country, preferred_currency, '
          'theme_dark, accent, is_suspended',
    ).eq('id', id).maybeSingle();
    if (profile == null) {
      throw const AuthException('Your account profile is missing. Contact the administrator.');
    }
    if (profile['is_suspended'] == true) {
      throw const AuthException('This account is suspended. Contact the administrator.');
    }
    final role = UserRole.values.byName(profile['role'] as String);
    Map<String, dynamic>? driver;
    if (role == UserRole.driver) {
      driver = await client.from('drivers').select(
        'driver_type, vehicle_description, plate_number, is_verified',
      ).eq('profile_id', id).maybeSingle();
      if (driver == null) {
        throw const AuthException('Your driver profile is missing. Contact the administrator.');
      }
    }
    return AppUser(
      username: profile['username'] as String,
      password: '', // Supabase manages the password.
      name: profile['full_name'] as String,
      phone: profile['phone'] as String,
      role: role,
      country: profile['country'] as String,
      currency: profile['preferred_currency'] as String,
      darkMode: profile['theme_dark'] as bool,
      accentName: profile['accent'] as String,
      driverType: driver?['driver_type'] as String?,
      vehicle: driver?['vehicle_description'] as String?,
      plate: driver?['plate_number'] as String?,
      verified: driver?['is_verified'] as bool? ?? role != UserRole.driver,
    );
  }
}
