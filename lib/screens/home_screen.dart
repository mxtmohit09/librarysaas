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
import 'attendance_history_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _navAnimController;

  @override
  void initState() {
    super.initState();
    _navAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _navAnimController.dispose();
    super.dispose();
  }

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
            const AttendanceHistoryScreen(),
            const ProfileScreen(),
          ];

    // ── Nav Items ──
    final List<_NavItem> navItems = isAdmin
        ? [
            _NavItem(icon: Icons.grid_view_rounded, activeIcon: Icons.grid_view_rounded, label: 'Overview'),
            _NavItem(icon: Icons.chair_alt_outlined, activeIcon: Icons.chair_alt_rounded, label: 'Seats'),
            _NavItem(icon: Icons.people_alt_outlined, activeIcon: Icons.people_alt_rounded, label: 'Students'),
            _NavItem(icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded, label: 'Fees'),
            _NavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, label: 'Logs'),
          ]
        : [
            _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
            _NavItem(icon: Icons.history_outlined, activeIcon: Icons.history_rounded, label: 'Attendance'),
            _NavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
          ];

    final currentIndex = ref.watch(homeTabControllerProvider);

    Widget content = Scaffold(
      backgroundColor: AppTheme.background,
      extendBody: true,
      appBar: _buildAppBar(config.name, isAdmin),
      body: IndexedStack(
        index: currentIndex,
        children: screens,
      ),
      bottomNavigationBar: _buildBottomNav(navItems, currentIndex),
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
                    margin: const EdgeInsets.symmetric(horizontal: 28),
                    padding: const EdgeInsets.all(36),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                      boxShadow: AppTheme.floatingShadow,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppTheme.brandColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.lock_rounded, size: 36, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Workspace Locked',
                          style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Your library workspace is pending verification. Our team will approve your account shortly.',
                          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary, height: 1.6),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ref.read(authProvider.notifier).logout();
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Sign Out'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.error,
                              side: const BorderSide(color: AppTheme.error, width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              ),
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

  PreferredSizeWidget _buildAppBar(String title, bool isAdmin) {
    return AppBar(
      backgroundColor: AppTheme.surface,
      scrolledUnderElevation: 0,
      titleSpacing: 20,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppTheme.brandColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              letterSpacing: -0.3,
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
                  color: AppTheme.brandColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
                child: Text(
                  'ADMIN',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ),
        _NotificationBell(isAdmin: isAdmin, onNavigateToStudents: () {
          ref.read(homeTabControllerProvider.notifier).state = 2;
        }),
        if (isAdmin)
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: const Icon(Icons.tune_rounded, size: 16, color: AppTheme.textSecondary),
              ),
              tooltip: 'Settings',
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryConfigScreen()));
              },
            ),
          ),
      ],
    );
  }

  Widget _buildBottomNav(List<_NavItem> navItems, int currentIndex) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        boxShadow: AppTheme.navShadow,
        border: const Border(top: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(
            children: List.generate(navItems.length, (i) {
              final item = navItems[i];
              final isActive = currentIndex == i;
              return Expanded(
                child: GestureDetector(
                  onTap: () => ref.read(homeTabControllerProvider.notifier).state = i,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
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
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            isActive ? item.activeIcon : item.icon,
                            key: ValueKey(isActive),
                            size: 22,
                            color: isActive ? AppTheme.brandColor : AppTheme.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive ? AppTheme.brandColor : AppTheme.textTertiary,
                          ),
                          child: Text(item.label),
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
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppTheme.radiusXl),
            topRight: Radius.circular(AppTheme.radiusXl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Notifications', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                    Text('Your recent updates', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                  ],
                ),
                if (notifications.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final repo = ref.read(libraryRepositoryProvider);
                      final user = ref.read(authProvider);
                      if (user != null) await repo.clearNotifications(user.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text('Clear All', style: GoogleFonts.inter(color: AppTheme.brandColor, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (notifications.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.notifications_off_outlined, size: 40, color: AppTheme.textTertiary),
                      const SizedBox(height: 12),
                      Text('No new notifications', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 15)),
                    ],
                  ),
                ),
              )
            else
              ...notifications.map((n) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.brandLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.brandMid),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.brandColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.notifications_rounded, color: Colors.white, size: 16),
                    ),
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
          icon: const Icon(Icons.notifications_outlined, color: AppTheme.textSecondary, size: 22),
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
            right: 10,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.error,
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                count > 9 ? '9+' : count.toString(),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }
}
