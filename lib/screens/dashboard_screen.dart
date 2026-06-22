import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import '../models/user_profile.dart';

import 'student_profile_detail_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LibraryConfig config = ref.watch(libraryConfigStreamProvider).value ?? ref.watch(libraryConfigProvider);
    final user = ref.watch(authProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);
    final logsAsync = ref.watch(logsStreamProvider);
    final usersAsync = ref.watch(usersStreamProvider);

    final seats = seatsAsync.value ?? [];
    final logs = logsAsync.value ?? [];
    final usersRaw = usersAsync.value ?? [];

    final users = usersRaw.where((u) => !u.isInactive).toList();

    final activeSeats = seats.where((s) => !s.isBlocked).toList();
    final activeSeatsCount = activeSeats.length;
    final occupied = activeSeats.where((s) => s.isOccupied).length;
    final available = activeSeats.where((s) => !s.isOccupied).length;

    final paidStudentsCount = users.where((u) => u.role == 'student' && u.feesStatus == 'paid').length;
    final feesDueCount = users.where((u) => u.role == 'student' && u.feesStatus == 'due').length;
    final collectedRevenue = paidStudentsCount * config.monthlyFee;
    final outstandingDues = feesDueCount * config.monthlyFee;
    final totalEarningPotential = activeSeatsCount * config.monthlyFee;

    final feesDue = feesDueCount;
    final occupancyPct = activeSeatsCount == 0 ? 0.0 : occupied / activeSeatsCount;
    final activeLogs = logs.where((l) => l.isActive).toList();
    final peakHour = _calculatePeakHour(logs);

    final now = DateTime.now();
    final expiringSoon = users.where((u) {
      if (u.role != 'student' || u.membershipExpiryDate == null) return false;
      final daysDiff = u.membershipExpiryDate!.difference(now).inDays;
      return daysDiff >= 0 && daysDiff <= 7;
    }).length;

    final newEnrollmentsThisMonth = users.where((u) {
      if (u.role != 'student') return false;
      return u.joinedDate.month == now.month && u.joinedDate.year == now.year && u.feesStatus == 'paid';
    }).length;

    int avgDailyAttendance = 0;
    if (logs.isNotEmpty) {
      final Map<String, Set<String>> dailyAttendees = {};
      for (var log in logs) {
        final dateKey = DateFormat('yyyy-MM-dd').format(log.checkInTime);
        dailyAttendees.putIfAbsent(dateKey, () => <String>{});
        dailyAttendees[dateKey]!.add(log.studentId);
      }
      if (dailyAttendees.isNotEmpty) {
        final totalAttendance = dailyAttendees.values.fold<int>(0, (sum, set) => sum + set.length);
        avgDailyAttendance = (totalAttendance / dailyAttendees.length).round();
      }
    }

    final initials = user != null
        ? user.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join()
        : 'AD';

    final hour = now.hour;
    final greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: RefreshIndicator(
        color: AppTheme.brandColor,
        onRefresh: () async => await Future.delayed(const Duration(milliseconds: 500)),
        child: CustomScrollView(
          slivers: [
            // ── Hero Header ──
            SliverToBoxAdapter(
              child: _buildHeroHeader(config.name, initials, user?.name ?? 'Admin', greeting),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              sliver: SliverList(
                delegate: SliverChildListDelegate([

                  // ── Occupancy Hero Card ──
                  _OccupancyHeroCard(
                    current: occupied,
                    total: activeSeatsCount,
                    pct: occupancyPct,
                    available: available,
                  ),
                  const SizedBox(height: 14),

                  // ── Financial Analytics Banner ──
                  _FinancialAnalyticsCard(
                    collectedRevenue: collectedRevenue,
                    outstandingDues: outstandingDues,
                    totalEarningPotential: totalEarningPotential,
                    paidCount: paidStudentsCount,
                    dueCount: feesDueCount,
                    activeSeatsCount: activeSeatsCount,
                  ),
                  const SizedBox(height: 14),

                  // ── Quick Stats Grid ──
                  Text(
                    'Quick Stats',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Expiring Soon',
                          value: expiringSoon.toString(),
                          sub: 'Next 7 days',
                          icon: Icons.access_time_filled_rounded,
                          color: AppTheme.warning,
                          lightColor: AppTheme.warningLight,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => ref.read(homeTabControllerProvider.notifier).state = 3,
                          child: _StatCard(
                            label: 'Fees Due',
                            value: feesDue.toString(),
                            sub: feesDue > 0 ? '$feesDue overdue' : 'All settled',
                            icon: Icons.account_balance_wallet_rounded,
                            color: feesDue > 0 ? AppTheme.error : AppTheme.success,
                            lightColor: feesDue > 0 ? AppTheme.errorLight : AppTheme.successLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Active Sessions',
                          value: activeLogs.length.toString(),
                          sub: 'Right now',
                          icon: Icons.sensors_rounded,
                          color: AppTheme.success,
                          lightColor: AppTheme.successLight,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Check-ins Today',
                          value: logs.where((l) => l.checkInTime.day == now.day).length.toString(),
                          sub: 'Total visits',
                          icon: Icons.today_rounded,
                          color: AppTheme.brandColor,
                          lightColor: AppTheme.brandLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Avg Attendance',
                          value: avgDailyAttendance.toString(),
                          sub: 'Students / day',
                          icon: Icons.groups_rounded,
                          color: const Color(0xFF8B5CF6),
                          lightColor: const Color(0xFFEDE9FE),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'New Enrollments',
                          value: newEnrollmentsThisMonth.toString(),
                          sub: 'This month',
                          icon: Icons.person_add_rounded,
                          color: const Color(0xFF10B981),
                          lightColor: const Color(0xFFD1FAE5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ── Live Activity Feed ──
                  _LiveFeedSection(logs: logs.take(8).toList()),
                  const SizedBox(height: 14),

                  // ── Peak Insight ──
                  _PeakInsightCard(peakHour: peakHour),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroHeader(String libName, String initials, String adminName, String greeting) {
    final now = DateTime.now();
    final timeStr = DateFormat('h:mm a').format(now);
    final dateStr = DateFormat('EEE, MMM d').format(now);

    final greetingIcon = now.hour < 12 ? '🌅' : now.hour < 17 ? '☀️' : '🌙';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: const Border(
          bottom: BorderSide(color: AppTheme.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$greetingIcon $greeting,',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      adminName,
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.8,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.brandColor, AppTheme.brandDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.brandColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    initials.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(Icons.auto_stories_rounded, color: AppTheme.brandColor, size: 16),
              const SizedBox(width: 6),
              Text(
                libName,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              // Date and time
              Icon(Icons.calendar_today_rounded, color: AppTheme.textTertiary, size: 11),
              const SizedBox(width: 4),
              Text(
                dateStr,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.access_time_rounded, color: AppTheme.textTertiary, size: 11),
              const SizedBox(width: 4),
              Text(
                timeStr,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _calculatePeakHour(List<CheckInLog> logs) {
    if (logs.isEmpty) return 'No data yet';
    final Map<int, int> hourCount = {};
    for (final log in logs) {
      final h = log.checkInTime.hour;
      hourCount[h] = (hourCount[h] ?? 0) + 1;
    }
    final peakH = hourCount.entries.reduce((a, b) => a.value > b.value ? a : b).key;
    final start = peakH < 12 ? '$peakH:00 AM' : '${peakH - 12 == 0 ? 12 : peakH - 12}:00 PM';
    final end = (peakH + 1) < 12
        ? '${peakH + 1}:00 AM'
        : '${(peakH + 1) - 12 == 0 ? 12 : (peakH + 1) - 12}:00 PM';
    return '$start – $end';
  }
}

// ─────────────────────────────────────────────
//  Occupancy Hero Card
// ─────────────────────────────────────────────
class _OccupancyHeroCard extends StatelessWidget {
  final int current, total, available;
  final double pct;

  const _OccupancyHeroCard({
    required this.current,
    required this.total,
    required this.pct,
    required this.available,
  });

  @override
  Widget build(BuildContext context) {
    final pctInt = (pct * 100).round();
    final (cardColor, statusLabel, statusIcon) = pct > 0.85
        ? (AppTheme.error, 'Almost Full', Icons.warning_amber_rounded)
        : pct > 0.6
            ? (AppTheme.warning, 'Getting Busy', Icons.trending_up_rounded)
            : (AppTheme.success, 'Plenty of Space', Icons.check_circle_rounded);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Solid top stripe
          Container(
            height: 4,
            color: cardColor,
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Donut chart
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Stack(
                    children: [
                      CustomPaint(
                        size: const Size(84, 84),
                        painter: _DonutPainter(pct: pct, color: cardColor),
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$pctInt%',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'full',
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SEAT OCCUPANCY',
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          color: AppTheme.textTertiary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '$current',
                              style: GoogleFonts.inter(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                                letterSpacing: -1.5,
                              ),
                            ),
                            TextSpan(
                              text: ' / $total seats',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppTheme.textTertiary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                        child: Container(
                          height: 6,
                          color: AppTheme.borderLight,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: pct.clamp(0.0, 1.0),
                            child: Container(
                              color: cardColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Badges
                      Row(
                        children: [
                          _SmallBadge(
                            label: '$available free',
                            color: AppTheme.success,
                            textColor: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          _SmallBadge(
                            label: statusLabel,
                            color: cardColor,
                            textColor: Colors.white,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double pct;
  final Color color;

  _DonutPainter({required this.pct, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    const stroke = 10.0;

    final bgPaint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    final rect = Rect.fromCircle(center: center, radius: radius);

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -3.14159 / 2, 2 * 3.14159 * pct, false, fgPaint);
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.pct != pct;
}

// ─────────────────────────────────────────────
//  Stat Card
// ─────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String label, value, sub;
  final IconData icon;
  final Color color;
  final Color lightColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.color,
    required this.lightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary, fontWeight: FontWeight.w600, letterSpacing: 0.3),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Icon(icon, size: 15, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, letterSpacing: -1),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Live Feed Section
// ─────────────────────────────────────────────
class _LiveFeedSection extends StatelessWidget {
  final List<CheckInLog> logs;
  const _LiveFeedSection({required this.logs});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.brandColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: const Icon(Icons.dynamic_feed_rounded, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Live Activity',
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                ),
                _LiveBadge(),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.border),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.timeline_rounded, size: 36, color: AppTheme.textTertiary),
                    const SizedBox(height: 8),
                    Text('No recent activity', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textTertiary)),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: logs.length,
              separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
              itemBuilder: (ctx, i) => _FeedItem(log: logs[i]),
            ),
        ],
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.successLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        border: Border.all(color: AppTheme.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: AppTheme.success, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text('LIVE', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.success, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}

class _FeedItem extends ConsumerWidget {
  final CheckInLog log;
  const _FeedItem({required this.log});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCheckIn = log.isActive;
    final timeStr = DateFormat('h:mm a').format(log.checkInTime);
    final initials = log.studentName.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();

    final users = ref.watch(usersStreamProvider).value ?? [];
    final studentProfile = users.cast<UserProfile?>().firstWhere(
      (u) => u?.id == log.studentId,
      orElse: () => null,
    );

    final itemWidget = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          _AvatarBadge(initials: initials, size: 38, fontSize: 13),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.studentName,
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${isCheckIn ? "Checked in →" : "Checked out ←"} Seat ${log.seatLabel}',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isCheckIn ? AppTheme.successLight : AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Text(
                  isCheckIn ? 'IN' : 'OUT',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isCheckIn ? AppTheme.success : AppTheme.textTertiary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(timeStr, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
            ],
          ),
        ],
      ),
    );

    if (studentProfile != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentProfileDetailScreen(student: studentProfile))),
        child: itemWidget,
      );
    }
    return itemWidget;
  }
}

// ─────────────────────────────────────────────
//  Peak Insight
// ─────────────────────────────────────────────
class _PeakInsightCard extends StatelessWidget {
  final String peakHour;
  const _PeakInsightCard({required this.peakHour});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF5),
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.2)),
        boxShadow: AppTheme.softShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.warning,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: const Icon(Icons.insights_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PEAK USAGE WINDOW',
                  style: GoogleFonts.inter(fontSize: 10, color: AppTheme.warningDark, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                ),
                const SizedBox(height: 4),
                Text(peakHour, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                const SizedBox(height: 2),
                Text('Schedule maintenance before peak hours.', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Shared Widgets
// ─────────────────────────────────────────────
class _AvatarBadge extends StatelessWidget {
  final String initials;
  final double size;
  final double fontSize;

  const _AvatarBadge({required this.initials, this.size = 44, this.fontSize = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.brandColor,
        borderRadius: BorderRadius.circular(size / 3.5),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandColor.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Text(
          initials.toUpperCase(),
          style: GoogleFonts.inter(fontSize: fontSize, fontWeight: FontWeight.w700, color: Colors.white),
        ),
      ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _SmallBadge({required this.label, required this.color, required this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: textColor)),
    );
  }
}

// ─────────────────────────────────────────────
//  Financial Analytics Card
// ─────────────────────────────────────────────
class _FinancialAnalyticsCard extends ConsumerWidget {
  final double collectedRevenue;
  final double outstandingDues;
  final double totalEarningPotential;
  final int paidCount;
  final int dueCount;
  final int activeSeatsCount;

  const _FinancialAnalyticsCard({
    required this.collectedRevenue,
    required this.outstandingDues,
    required this.totalEarningPotential,
    required this.paidCount,
    required this.dueCount,
    required this.activeSeatsCount,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return GestureDetector(
      onTap: () {
        _showFinancialDetailsBottomSheet(
          context,
          ref,
          collectedRevenue: collectedRevenue,
          outstandingDues: outstandingDues,
          totalEarningPotential: totalEarningPotential,
          paidCount: paidCount,
          dueCount: dueCount,
          activeSeatsCount: activeSeatsCount,
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.brandColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
          boxShadow: AppTheme.softShadow,
          border: Border.all(color: AppTheme.brandDark.withValues(alpha: 0.1), width: 1),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              top: -10,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'REVENUE OVERVIEW',
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.7), letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        fmt.format(collectedRevenue),
                        style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$paidCount paid · ${fmt.format(outstandingDues)} outstanding',
                        style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Text('Details', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 15),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void _showFinancialDetailsBottomSheet(
  BuildContext context,
  WidgetRef ref, {
  required double collectedRevenue,
  required double outstandingDues,
  required double totalEarningPotential,
  required int paidCount,
  required int dueCount,
  required int activeSeatsCount,
}) {
  final fmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  final unleasedPotential = (totalEarningPotential - collectedRevenue - outstandingDues).clamp(0.0, double.infinity);

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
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
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Business Analytics', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                    Text('Current Month Summary', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                  ],
                ),
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppTheme.surfaceVariant, borderRadius: BorderRadius.circular(AppTheme.radiusSm)),
                    child: const Icon(Icons.close_rounded, color: AppTheme.textSecondary, size: 18),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: _MiniFinancialCard(
                    label: 'Collected',
                    value: fmt.format(collectedRevenue),
                    sub: '$paidCount paid',
                    gradient: AppTheme.successGradient,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MiniFinancialCard(
                    label: 'Outstanding',
                    value: fmt.format(outstandingDues),
                    sub: '$dueCount pending',
                    gradient: AppTheme.errorGradient,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monthly Potential', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.8))),
                  const SizedBox(height: 4),
                  Text(fmt.format(totalEarningPotential), style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text('Based on $activeSeatsCount active seats', style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Text('Revenue Distribution', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            _StackedRevenueBar(
              collected: collectedRevenue,
              dues: outstandingDues,
              unleased: unleasedPotential,
              total: totalEarningPotential > 0 ? totalEarningPotential : 1.0,
            ),
            const SizedBox(height: 16),

            _RevenueLegend(gradient: AppTheme.successGradient, label: 'Collected', value: fmt.format(collectedRevenue)),
            const SizedBox(height: 10),
            _RevenueLegend(gradient: AppTheme.errorGradient, label: 'Outstanding Dues', value: fmt.format(outstandingDues)),
            const SizedBox(height: 10),
            _RevenueLegend(
              gradient: const LinearGradient(colors: [AppTheme.border, AppTheme.borderLight]),
              label: 'Unfilled Potential',
              value: fmt.format(unleasedPotential),
            ),
            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  ref.read(homeTabControllerProvider.notifier).state = 3;
                },
                icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
                label: const Text('Manage Fees'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.brandColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _MiniFinancialCard extends StatelessWidget {
  final String label, value, sub;
  final LinearGradient gradient;

  const _MiniFinancialCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(value, style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 4),
          Text(sub, style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _StackedRevenueBar extends StatelessWidget {
  final double collected, dues, unleased, total;
  const _StackedRevenueBar({required this.collected, required this.dues, required this.unleased, required this.total});

  @override
  Widget build(BuildContext context) {
    final actualTotal = (collected + dues + unleased).clamp(total, double.infinity);
    final pctCollected = collected / actualTotal;
    final pctDues = dues / actualTotal;
    final pctUnleased = unleased / actualTotal;

    return Container(
      height: 14,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        color: AppTheme.borderLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          if (pctCollected > 0)
            Expanded(
              flex: (pctCollected * 1000).toInt(),
              child: Container(
                decoration: const BoxDecoration(gradient: AppTheme.successGradient),
              ),
            ),
          if (pctDues > 0)
            Expanded(
              flex: (pctDues * 1000).toInt(),
              child: Container(
                decoration: const BoxDecoration(gradient: AppTheme.errorGradient),
              ),
            ),
          if (pctUnleased > 0)
            Expanded(
              flex: (pctUnleased * 1000).toInt(),
              child: Container(color: AppTheme.border),
            ),
        ],
      ),
    );
  }
}

class _RevenueLegend extends StatelessWidget {
  final LinearGradient gradient;
  final String label, value;
  const _RevenueLegend({required this.gradient, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 10),
            Text(label, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textSecondary)),
          ],
        ),
        Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
      ],
    );
  }
}
