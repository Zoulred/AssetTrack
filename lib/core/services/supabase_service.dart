import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser => client.auth.currentUser;
  static bool get isLoggedIn => currentUser != null;
  static final ValueNotifier<String?> currentRoleNotifier =
      ValueNotifier<String?>(null);
  static String? get currentRole => currentRoleNotifier.value;

  static void setCurrentRole(String? role) {
    currentRoleNotifier.value = role;
  }
}
