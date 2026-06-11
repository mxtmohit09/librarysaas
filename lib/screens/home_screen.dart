import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';
import 'seat_map_screen.dart';
import 'student_directory_screen.dart';
import 'audit_log_screen.dart';
import 'profile_screen.dart';
import 'library_config_screen.dart';
import 'fee_management_screen.dart';
import 'pending_approval_screen.dart';
import 'student_dashboard_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider);
    final config = ref.watch(libraryConfigProvider);
    if (user == null) return const Scaffold();

    final isAdmin = user.role == 'admin';

    if (!user.isApproved && !isAdmin) {
      return const PendingApprovalScreen();
    }

    // ── Screens ──
    final List<Widget> screens = isAdmin
        ? [
            const DashboardScreen(),
            const SeatMapScreen(),
            const StudentDirectoryScreen(),
            const FeeManagementScreen(),
            const AuditLogScreen(),
          ]
        : [
            const StudentDashboardScreen(),
            const ProfileScreen(),
          ];

    // ── Nav Items ──
    final List<_NavItem> navItems = isAdmin
        ? [
            _NavItem(icon: Icons.dashboard_rounded, activeIcon: Icons.dashboard_rounded, label: 'Home'),
            _NavItem(icon: Icons.event_seat_outlined, activeIcon: Icons.event_seat_rounded, label: 'Map'),
            _NavItem(icon: Icons.group_outlined, activeIcon: Icons.group_rounded, label: 'Students'),
            _NavItem(icon: Icons.payments_outlined, activeIcon: Icons.payments_rounded, label: 'Fees'),
            _NavItem(icon: Icons.history_rounded, activeIcon: Icons.history_rounded, label: 'Logs'),
          ]
        : [
            _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
            _NavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
          ];

    Widget content = Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(config.name, isAdmin),
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: _buildBottomNav(navItems),
    );

    if (!user.isApproved && isAdmin) {
      return Stack(
        children: [
          IgnorePointer(child: content),
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.7),
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.brandColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.lock_outline_rounded, size: 48, color: AppTheme.brandColor),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Workspace Locked',
                          style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Your library workspace is currently locked pending verification. Please wait for the developers to approve your account before managing your library.',
                          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary, height: 1.5),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ref.read(authProvider.notifier).logout();
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Log Out'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.error,
                              side: const BorderSide(color: AppTheme.error),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return content;
  }

  PreferredSizeWidget? _buildAppBar(String title, bool isAdmin) {
    return AppBar(
      backgroundColor: AppTheme.surface,
      scrolledUnderElevation: 0,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_stories_rounded, color: AppTheme.brandColor),
          const SizedBox(width: 8),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
      actions: [
        if (isAdmin)
          Container(
            margin: const EdgeInsets.only(right: 4),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.brandLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
                child: Text(
                  'ADMIN',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        _NotificationBell(isAdmin: isAdmin, onNavigateToStudents: () {
          setState(() => _currentIndex = 2);
        }),
        if (isAdmin)
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppTheme.textSecondary),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryConfigScreen()));
            },
          ),
        IconButton(
          icon: const Icon(Icons.logout_rounded, size: 20, color: AppTheme.textSecondary),
          tooltip: 'Log Out',
          onPressed: () => _confirmLogout(),
        ),
      ],
    );
  }

  Widget _buildBottomNav(List<_NavItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: const Border(top: BorderSide(color: AppTheme.border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final isActive = _currentIndex == i;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _currentIndex = i),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppTheme.brandColor.withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isActive ? item.activeIcon : item.icon,
                          size: 22,
                          color: isActive ? AppTheme.brandColor : AppTheme.textTertiary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive ? AppTheme.brandColor : AppTheme.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  void _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        title: Text('Log Out',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        content: Text('Are you sure you want to log out?',
            style: GoogleFonts.inter(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Log Out',
                style: GoogleFonts.inter(color: AppTheme.error, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      ref.read(authProvider.notifier).logout();
    }
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem({required this.icon, required this.activeIcon, required this.label});
}

class _NotificationBell extends ConsumerWidget {
  final bool isAdmin;
  final VoidCallback onNavigateToStudents;

  const _NotificationBell({required this.isAdmin, required this.onNavigateToStudents});

  void _showStudentNotifications(BuildContext context, WidgetRef ref, List<String> notifications) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(AppTheme.radiusXl), topRight: Radius.circular(AppTheme.radiusXl)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Notifications', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                if (notifications.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final repo = ref.read(libraryRepositoryProvider);
                      final user = ref.read(authProvider);
                      if (user != null) {
                        await repo.clearNotifications(user.id);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text('Clear All', style: GoogleFonts.inter(color: AppTheme.brandColor, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (notifications.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('No new notifications', style: GoogleFonts.inter(color: AppTheme.textSecondary))),
              )
            else
              ...notifications.map((n) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppTheme.surface, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_rounded, color: AppTheme.brandColor, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Text(n, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textPrimary))),
                  ],
                ),
              )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    int count = 0;
    
    if (isAdmin) {
      final usersAsync = ref.watch(usersStreamProvider);
      final users = usersAsync.value ?? [];
      count = users.where((u) => u.role == 'student' && !u.isApproved).length;
    } else {
      final user = ref.watch(authProvider);
      count = user?.notifications.length ?? 0;
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded, color: AppTheme.textSecondary),
          tooltip: 'Notifications',
          onPressed: () {
            if (isAdmin) {
              onNavigateToStudents();
            } else {
              final user = ref.read(authProvider);
              if (user != null) {
                _showStudentNotifications(context, ref, user.notifications);
              }
            }
          },
        ),
        if (count > 0)
          Positioned(
            right: 8,
            top: 12,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
              child: Text(
                count > 9 ? '9+' : count.toString(),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
              ),
            ),
          ),
      ],
    );
  }
}
