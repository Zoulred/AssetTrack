import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.location,
  });

  final String location;

  @override
  Widget build(BuildContext context) {
    final isAdmin = SupabaseService.currentRole == 'admin';
    final items = isAdmin
        ? const [
            _NavigationItem(Icons.home_rounded, 'Dashboard', '/dashboard'),
            _NavigationItem(Icons.devices_rounded, 'Devices', '/devices'),
            _NavigationItem(
                Icons.confirmation_num_rounded, 'Tickets', '/admin/tickets'),
            _NavigationItem(Icons.build_rounded, 'Maintenance', '/maintenance'),
            _NavigationItem(Icons.menu_rounded, 'More', '/more'),
          ]
        : const [
            _NavigationItem(Icons.home_rounded, 'Home', '/employee'),
            _NavigationItem(Icons.confirmation_num_rounded, 'My Tickets',
                '/employee/tickets'),
            _NavigationItem(
                Icons.devices_rounded, 'My Devices', '/employee/devices'),
            _NavigationItem(Icons.person_rounded, 'Profile', '/profile'),
          ];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg.withValues(alpha: 0.98),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (final item in items)
                Expanded(
                  child: _navItem(
                    context,
                    item,
                    _isSelected(item.route, location),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isSelected(String route, String path) {
    if (path == route) return true;
    if (route == '/admin/tickets' && path.startsWith('/admin/tickets')) {
      return true;
    }
    if (route == '/employee/tickets' && path.startsWith('/employee/tickets')) {
      return true;
    }
    if (route == '/maintenance' && path.startsWith('/maintenance')) {
      return true;
    }
    return false;
  }

  Widget _navItem(
    BuildContext context,
    _NavigationItem item,
    bool active,
  ) {
    final color = active ? AppColors.accentCyan : AppColors.textSecondary;
    return InkWell(
      onTap: () => context.go(item.route),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: active ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem(this.icon, this.label, this.route);

  final IconData icon;
  final String label;
  final String route;
}
