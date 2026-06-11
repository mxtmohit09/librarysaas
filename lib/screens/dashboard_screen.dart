import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import 'fee_management_screen.dart';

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
    final users = usersAsync.value ?? [];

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

    final initials = user != null
        ? user.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join()
        : 'AD';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: RefreshIndicator(
        color: AppTheme.brandColor,
        onRefresh: () async => await Future.delayed(const Duration(milliseconds: 500)),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(config.name, initials, user?.name ?? 'Admin')),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // ── Occupancy Hero Card ──
                  _OccupancyHeroCard(
                    current: occupied,
                    total: activeSeatsCount,
                    pct: occupancyPct,
                    available: available,
                  ),
                  const SizedBox(height: 12),

                  // ── Financial Analytics Card ──
                  _FinancialAnalyticsCard(
                    collectedRevenue: collectedRevenue,
                    outstandingDues: outstandingDues,
                    totalEarningPotential: totalEarningPotential,
                    paidCount: paidStudentsCount,
                    dueCount: feesDueCount,
                    activeSeatsCount: activeSeatsCount,
                  ),
                  const SizedBox(height: 12),

                  // ── Stat Grid ──
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Expiring Soon',
                          value: expiringSoon.toString(),
                          sub: 'Next 7 days',
                          icon: Icons.access_time_filled_rounded,
                          iconColor: AppTheme.warning,
                          iconBg: AppTheme.warningLight,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const FeeManagementScreen()),
                            );
                          },
                          child: _StatCard(
                            label: 'Fees Due',
                            value: feesDue.toString(),
                            sub: feesDue > 0 ? '$feesDue overdue' : 'All paid',
                            subColor: feesDue > 0 ? AppTheme.error : AppTheme.success,
                            icon: Icons.payments_rounded,
                            iconColor: feesDue > 0 ? AppTheme.error : AppTheme.success,
                            iconBg: feesDue > 0 ? AppTheme.errorLight : AppTheme.successLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Active Sessions',
                          value: activeLogs.length.toString(),
                          sub: 'Right now',
                          icon: Icons.sensors_rounded,
                          iconColor: AppTheme.success,
                          iconBg: AppTheme.successLight,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          label: 'Total Today',
                          value: logs
                              .where((l) =>
                                  l.checkInTime.day == DateTime.now().day)
                              .length
                              .toString(),
                          sub: 'Check-ins',
                          icon: Icons.today_rounded,
                          iconColor: AppTheme.warning,
                          iconBg: AppTheme.warningLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── Live Activity Feed ──
                  _LiveFeedSection(logs: logs.take(8).toList()),
                  const SizedBox(height: 16),

                  // ── Peak Insight Card ──
                  _PeakInsightCard(peakHour: peakHour),
                  const SizedBox(height: 80),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String libName, String initials, String adminName) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dashboard Overview',
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$greeting, ${adminName.split(' ').first}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _AvatarBadge(initials: initials),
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
    final color = pct > 0.85
        ? AppTheme.error
        : pct > 0.6
            ? AppTheme.warning
            : AppTheme.success;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          // Donut
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              children: [
                CustomPaint(
                  size: const Size(80, 80),
                  painter: _DonutPainter(pct: pct, color: color),
                ),
                Center(
                  child: Text(
                    '$pctInt%',
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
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
                  'Current Occupancy',
                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                ),
                const SizedBox(height: 4),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '$current',
                        style: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                      ),
                      TextSpan(
                        text: ' / $total',
                        style: GoogleFonts.inter(fontSize: 16, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _SmallBadge(label: '$available free', color: AppTheme.success),
                  ],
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
    final radius = size.width / 2 - 6;
    final stroke = 10.0;

    final bgPaint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5707963267948966, // -π/2
      2 * 3.141592653589793 * pct,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.pct != pct || old.color != color;
}

// ─────────────────────────────────────────────
//  Stat Card
// ─────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String label, value, sub;
  final IconData icon;
  final Color iconColor, iconBg;
  final Color? subColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: GoogleFonts.inter(
                      fontSize: 11, color: AppTheme.textTertiary, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 14, color: iconColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value,
              style: GoogleFonts.inter(
                  fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 3),
          Text(sub,
              style: GoogleFonts.inter(
                  fontSize: 12, color: subColor ?? AppTheme.textTertiary, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}


// ─────────────────────────────────────────────
//  Live Feed
// ─────────────────────────────────────────────
class _LiveFeedSection extends StatelessWidget {
  final List<CheckInLog> logs;
  const _LiveFeedSection({required this.logs});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Text('Live Activity Feed',
                    style: GoogleFonts.inter(
                        fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.successLight,
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text('LIVE',
                          style: GoogleFonts.inter(
                              fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.success)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text('No recent activity',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textTertiary)),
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

class _FeedItem extends StatelessWidget {
  final CheckInLog log;
  const _FeedItem({required this.log});

  @override
  Widget build(BuildContext context) {
    final isCheckIn = log.isActive;
    final timeStr = DateFormat('h:mm a').format(log.checkInTime);
    final initials = log.studentName.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _AvatarBadge(initials: initials, size: 36, fontSize: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(log.studentName,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                Text(
                  '${isCheckIn ? "checked in to" : "checked out from"} Seat ${log.seatLabel}',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isCheckIn ? AppTheme.successLight : AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
                child: Icon(
                  isCheckIn ? Icons.login_rounded : Icons.logout_rounded,
                  size: 12,
                  color: isCheckIn ? AppTheme.success : AppTheme.textTertiary,
                ),
              ),
              const SizedBox(height: 4),
              Text(timeStr,
                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
            ],
          ),
        ],
      ),
    );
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
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.warningLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.insights_rounded, color: AppTheme.warning, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Peak Usage Window',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppTheme.textTertiary, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
                const SizedBox(height: 4),
                Text(peakHour,
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                const SizedBox(height: 2),
                Text('Prioritise maintenance before peak hours.',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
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

  const _AvatarBadge({required this.initials, this.size = 42, this.fontSize = 15});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.brandColor,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Center(
        child: Text(
          initials.toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _SmallBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Financial Analytics
// ─────────────────────────────────────────────
class _FinancialAnalyticsCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        _showFinancialDetailsBottomSheet(
          context,
          collectedRevenue: collectedRevenue,
          outstandingDues: outstandingDues,
          totalEarningPotential: totalEarningPotential,
          paidCount: paidCount,
          dueCount: dueCount,
          activeSeatsCount: activeSeatsCount,
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.brandColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.floatingShadow,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.analytics_rounded, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Financial Analytics',
                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text('Tap to view business insights & revenue',
                      style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

void _showFinancialDetailsBottomSheet(
  BuildContext context, {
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
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppTheme.radiusXl),
            topRight: Radius.circular(AppTheme.radiusXl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                  icon: const Icon(Icons.close_rounded, color: AppTheme.textSecondary),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: _MiniFinancialCard(
                    label: 'Collected Revenue',
                    value: fmt.format(collectedRevenue),
                    sub: '$paidCount paid',
                    color: AppTheme.success,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MiniFinancialCard(
                    label: 'Outstanding Dues',
                    value: fmt.format(outstandingDues),
                    sub: '$dueCount pending',
                    color: AppTheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monthly Earning Potential', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textTertiary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(fmt.format(totalEarningPotential), style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.brandColor)),
                  const SizedBox(height: 2),
                  Text('Based on $activeSeatsCount active physical seats', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text('Revenue Distribution', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            _StackedRevenueBar(
              collected: collectedRevenue,
              dues: outstandingDues,
              unleased: unleasedPotential,
              total: totalEarningPotential > 0 ? totalEarningPotential : 1.0,
            ),
            const SizedBox(height: 20),

            _RevenueLegend(color: AppTheme.success, label: 'Collected', value: fmt.format(collectedRevenue)),
            const SizedBox(height: 8),
            _RevenueLegend(color: AppTheme.error, label: 'Outstanding Dues', value: fmt.format(outstandingDues)),
            const SizedBox(height: 8),
            _RevenueLegend(color: AppTheme.border, label: 'Unfilled Potential', value: fmt.format(unleasedPotential)),
            
            const SizedBox(height: 32),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FeeManagementScreen()),
                  );
                },
                icon: const Icon(Icons.payments_rounded, size: 18),
                label: const Text('Manage Student Fees'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      );
    },
  );
}

class _MiniFinancialCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _MiniFinancialCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value, style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(sub, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _StackedRevenueBar extends StatelessWidget {
  final double collected;
  final double dues;
  final double unleased;
  final double total;

  const _StackedRevenueBar({
    required this.collected,
    required this.dues,
    required this.unleased,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final actualTotal = (collected + dues + unleased).clamp(total, double.infinity);
    final pctCollected = collected / actualTotal;
    final pctDues = dues / actualTotal;
    final pctUnleased = unleased / actualTotal;

    return Container(
      height: 12,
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
              child: Container(color: AppTheme.success),
            ),
          if (pctDues > 0)
            Expanded(
              flex: (pctDues * 1000).toInt(),
              child: Container(color: AppTheme.error),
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
  final Color color;
  final String label;
  final String value;

  const _RevenueLegend({required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Text(label, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textPrimary)),
          ],
        ),
        Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
      ],
    );
  }
}
