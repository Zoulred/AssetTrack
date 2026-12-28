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

  Future<void> signOut() => SupabaseService.client.auth.signOut();

  Future<void> resetPassword(String email) =>
      SupabaseService.client.auth.resetPasswordForEmail(email);
}

final authServiceProvider = Provider((_) => AuthService());
