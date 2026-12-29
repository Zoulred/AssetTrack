import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';
import '../../../features/authentication/providers/auth_provider.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';

class MainShell extends ConsumerStatefulWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  RealtimeChannel? _profileChannel;

  @override
  void initState() {
    super.initState();
    _watchProfileChanges();
  }

  void _watchProfileChanges() {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;
    _profileChannel = SupabaseService.client
        .channel('inventra-profile-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) {
            if (mounted) ref.invalidate(currentProfileProvider);
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _profileChannel;
    if (channel != null) {
      unawaited(SupabaseService.client.removeChannel(channel));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(currentProfileProvider);
    final location = GoRouterState.of(context).matchedLocation;
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: location.startsWith('/reports')
          ? null
          : AppBottomNavigation(location: location),
    );
  }
}
