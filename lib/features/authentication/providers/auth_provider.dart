import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';

final authStateProvider = StreamProvider<AuthState>((ref) {
  return SupabaseService.client.auth.onAuthStateChange;
});

final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateProvider);
  return SupabaseService.currentUser;
});

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.isActive,
    this.department,
    this.position,
  });

  final String id;
  final String fullName;
  final String email;
  final String role;
  final bool isActive;
  final String? department;
  final String? position;

  bool get isAdmin => role == 'admin';
}

final currentProfileProvider = FutureProvider<UserProfile?>((ref) async {
  ref.watch(authStateProvider);
  if (SupabaseService.currentUser == null) {
    SupabaseService.setCurrentRole(null);
    return null;
  }
  return ref.watch(authServiceProvider).getCurrentProfile();
});

class AuthService {
  Future<void> signIn(String email, String password) async {
    await SupabaseService.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<bool> signUp(String email, String password, String fullName) async {
    final response = await SupabaseService.client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
    return response.session != null;
  }

  Future<UserProfile> getCurrentProfile() async {
    final user = SupabaseService.currentUser;
    if (user == null) {
      SupabaseService.setCurrentRole(null);
      throw StateError('Sign in before loading your profile.');
    }

    final row = await SupabaseService.client
        .from('profiles')
        .select('id, full_name, email, role, is_active, department, position')
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) {
      throw StateError(
        'Your Inventra profile is missing. Contact your system administrator.',
      );
    }

    final role = row['role'] as String?;
    if (role != 'admin' && role != 'employee') {
      throw StateError(
          'Your account has an unsupported role. Contact support.');
    }
    if (row['is_active'] != true) {
      SupabaseService.setCurrentRole(null);
      await SupabaseService.client.auth.signOut();
      throw StateError(
        'Your account is deactivated. Contact your system administrator.',
      );
    }

    final profile = UserProfile(
      id: user.id,
      fullName: (row['full_name'] as String?)?.trim().isNotEmpty == true
          ? (row['full_name'] as String).trim()
          : user.email?.split('@').first ?? 'User',
      email: user.email ?? (row['email'] as String? ?? ''),
      role: role!,
      isActive: true,
      department: row['department'] as String?,
      position: row['position'] as String?,
    );
    SupabaseService.setCurrentRole(profile.role);
    return profile;
  }

  Future<void> signOut() => SupabaseService.client.auth.signOut();

  Future<void> resetPassword(String email) =>
      SupabaseService.client.auth.resetPasswordForEmail(email);
}

final authServiceProvider = Provider((_) => AuthService());
