import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';
import '../models/fee_payment.dart';
import 'attendance_history_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);
    final logsAsync = ref.watch(logsStreamProvider);
    final config = ref.watch(libraryConfigProvider);

    if (user == null) return const SizedBox();

    final seats = seatsAsync.value ?? [];
    final logs = logsAsync.value ?? [];

    final assignedSeat = seats.cast<dynamic>().firstWhere(
          (s) => s.assignedStudentId == user.id,
          orElse: () => null,
        );

    final userLogs = logs.where((l) => l.studentId == user.id).toList()
      ..sort((a, b) => b.checkInTime.compareTo(a.checkInTime));
      
    final recentLogs = userLogs.where((l) => l.checkInTime.isAfter(DateTime.now().subtract(const Duration(days: 7)))).toList();

    final isPaid = user.feesStatus == 'paid';
    final initials = user.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                // ── Profile Hero ──
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    border: const Border(bottom: BorderSide(color: AppTheme.border)),
                  ),
                  child: Column(
                    children: [
                      // Avatar
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppTheme.brandColor,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.brandColor.withValues(alpha: 0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            initials.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        user.name,
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone_outlined, size: 13, color: AppTheme.textTertiary),
                          const SizedBox(width: 4),
                          Text(
                            user.phone,
                            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        user.email,
                        style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textTertiary),
                      ),
                    ],
                  ),
                ),

                // ── Active Session Card ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: assignedSeat != null
                      ? _AssignedSeatCard(seat: assignedSeat, ref: ref, user: user)
                      : _NoSessionCard(config: config),
                ),
                const SizedBox(height: 12),

                // ── Membership Card ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _MembershipCard(isPaid: isPaid, user: user),
                ),
                const SizedBox(height: 12),

                // ── Fee Payment History ──
                _buildFeeHistoryCard(ref, user.id),
                const SizedBox(height: 12),

                // ── Quick Actions ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.history_rounded,
                          label: 'Attendance',
                          sub: 'View History',
                          color: AppTheme.info,
                          bgColor: AppTheme.infoLight,
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => AttendanceHistoryScreen(preloadedLogs: userLogs)));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.notifications_outlined,
                          label: 'Alerts',
                          sub: '${user.notifications.length} Messages',
                          color: AppTheme.warning,
                          bgColor: AppTheme.warningLight,
                          onTap: () => _showNotifications(context, user.notifications),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ── Reminder ──
                if (!isPaid)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.errorLight,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        border: Border.all(color: AppTheme.error.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: AppTheme.error, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your fees are overdue. Please contact your library admin.',
                              style: GoogleFonts.inter(
                                  fontSize: 13, color: AppTheme.error, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (isPaid)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.brandLight,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        border: Border.all(color: AppTheme.brandColor.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: AppTheme.brandColor, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Please remember to clear your desk before checking out.',
                              style: GoogleFonts.inter(
                                  fontSize: 13, color: AppTheme.brandDark, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Recent Activity ──
                if (recentLogs.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Row(
                      children: [
                        Text('Recent Activity (7 days)',
                            style: GoogleFonts.inter(
                                fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...recentLogs.take(4).map((log) => Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                            boxShadow: AppTheme.cardShadow,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: log.isActive ? AppTheme.successLight : AppTheme.surfaceVariant,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  log.isActive ? Icons.login_rounded : Icons.logout_rounded,
                                  size: 14,
                                  color: log.isActive ? AppTheme.success : AppTheme.textTertiary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Seat ${log.seatLabel}',
                                        style: GoogleFonts.inter(
                                            fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                                    Text(DateFormat('MMM d, h:mm a').format(log.checkInTime),
                                        style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
                                    if (!log.isActive && log.checkedOutByName != null && log.checkedOutByName != user.name)
                                      Text('Checked out by ${log.checkedOutByName}',
                                          style: GoogleFonts.inter(fontSize: 10, color: AppTheme.error, fontWeight: FontWeight.w600)),
                                    if (log.isActive && log.checkedInByName != user.name)
                                      Text('Checked in by ${log.checkedInByName}',
                                          style: GoogleFonts.inter(fontSize: 10, color: AppTheme.success, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              Text(
                                log.isActive ? 'Active' : 'Done',
                                style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: log.isActive ? AppTheme.success : AppTheme.textTertiary,
                                    fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
                const SizedBox(height: 80),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeeHistoryCard(WidgetRef ref, String studentId) {
    final feePaymentsAsync = ref.watch(feePaymentsStreamProvider(studentId));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.cardShadow,
          border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'FEE PAYMENT HISTORY',
                  style: GoogleFonts.inter(
                      fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5),
                ),
                const Icon(Icons.history_edu_rounded, size: 16, color: AppTheme.textTertiary),
              ],
            ),
            const SizedBox(height: 12),
            feePaymentsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: CircularProgressIndicator(color: AppTheme.brandColor, strokeWidth: 2),
                ),
              ),
              error: (err, _) {
                print('Error loading fee history: $err');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Could not load payment history.',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic),
                    textAlign: TextAlign.center,
                  ),
                );
              },
              data: (payments) {
                if (payments.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No payment transactions logged.',
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic),
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: payments.length.clamp(0, 3),
                  separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
                  itemBuilder: (context, index) {
                    final payment = payments[index];
                    final formattedDate = DateFormat('dd MMM yyyy').format(payment.paidDate);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.successLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              size: 16,
                              color: AppTheme.success,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  payment.planName ?? 'Monthly Fee',
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formattedDate,
                                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${payment.amount.toStringAsFixed(0)}',
                            style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppTheme.success,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showNotifications(BuildContext context, List<String> notifications) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl)),
      ),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(
              'Library Alerts',
              style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
          ),
          const Divider(color: AppTheme.border),
          if (notifications.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: Text('No new alerts.',
                    style: GoogleFonts.inter(color: AppTheme.textSecondary)),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notifications.length,
                itemBuilder: (ctx, i) => ListTile(
                  leading: const Icon(Icons.notifications_active_rounded, color: AppTheme.warning),
                  title: Text(notifications[i], style: GoogleFonts.inter(fontSize: 14)),
                ),
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _AssignedSeatCard extends StatelessWidget {
  final dynamic seat;
  final WidgetRef ref;
  final dynamic user;

  const _AssignedSeatCard({required this.seat, required this.ref, required this.user});

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(libraryRepositoryProvider);
    final isOccupied = seat.isOccupied && seat.currentStudentId == user.id;
    final checkInTime = seat.checkInTime != null
        ? DateFormat('h:mm a').format(seat.checkInTime)
        : '--';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('PERMANENT SEAT',
                  style: GoogleFonts.inter(
                      fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isOccupied ? AppTheme.successLight : AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
                child: Row(
                  children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: isOccupied ? AppTheme.success : AppTheme.textSecondary, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                    Text(isOccupied ? 'Present' : 'Absent', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: isOccupied ? AppTheme.success : AppTheme.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Assigned Seat:',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500)),
          Text(seat.seatLabel,
              style: GoogleFonts.inter(fontSize: 32, fontWeight: FontWeight.w800, color: AppTheme.brandColor)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_seat_rounded, size: 16, color: AppTheme.textTertiary),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Study Floor',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textPrimary)),
                    if (isOccupied)
                      Text('Since $checkInTime today',
                          style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: isOccupied
              ? ElevatedButton.icon(
                  onPressed: () async {
                    await repo.checkOut(seatId: seat.id, checkedOutByUserId: user.id);
                  },
                  icon: const Icon(Icons.logout_rounded, size: 16),
                  label: const Text('Check Out'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                    elevation: 0,
                    textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                )
              : ElevatedButton.icon(
                  onPressed: () async {
                    await repo.checkIn(
                      seatId: seat.id,
                      studentId: user.id,
                      studentName: user.name,
                      studentPhone: user.phone,
                      shift: 'full_day',
                      checkedInByUserId: user.id,
                    );
                  },
                  icon: const Icon(Icons.login_rounded, size: 16),
                  label: const Text('Check In'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                    elevation: 0,
                    textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _NoSessionCard extends StatelessWidget {
  final dynamic config;
  const _NoSessionCard({required this.config});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.event_seat_outlined, size: 22, color: AppTheme.textTertiary),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('No Active Session',
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
              Text('Tap a seat on the map to check in',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MembershipCard extends StatelessWidget {
  final bool isPaid;
  final UserProfile user;
  const _MembershipCard({required this.isPaid, required this.user});

  @override
  Widget build(BuildContext context) {
    final hasPlan = user.subscriptionPlanName != null && user.subscriptionPlanName!.isNotEmpty;
    final expiryText = user.membershipExpiryDate != null
        ? DateFormat('MMM d, yyyy').format(user.membershipExpiryDate!)
        : 'N/A';
    final isExpired = user.membershipExpiryDate != null && user.membershipExpiryDate!.isBefore(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Membership',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                  const SizedBox(height: 4),
                  Text(isPaid ? (isExpired ? 'Fees paid, but expired' : 'Fees are up to date') : 'Fees are overdue',
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          color: (isPaid && !isExpired) ? AppTheme.success : AppTheme.error)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isPaid ? AppTheme.successLight : AppTheme.errorLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  border: Border.all(
                    color: isPaid ? AppTheme.success.withValues(alpha: 0.3) : AppTheme.error.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPaid ? Icons.check_circle_rounded : Icons.warning_rounded,
                      size: 14,
                      color: isPaid ? AppTheme.success : AppTheme.error,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isPaid ? 'Paid' : 'Due',
                      style: GoogleFonts.inter(
                          fontSize: 12, fontWeight: FontWeight.w700,
                          color: isPaid ? AppTheme.success : AppTheme.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Subscription Plan',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textTertiary)),
                  const SizedBox(height: 2),
                  Text(hasPlan ? user.subscriptionPlanName! : 'No Active Plan',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Expiry Date',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textTertiary)),
                  const SizedBox(height: 2),
                  Text(expiryText,
                      style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isExpired ? AppTheme.error : AppTheme.textPrimary)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label, sub;
  final Color color, bgColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.sub,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.cardShadow,
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 10),
          Text(label,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          Text(sub,
              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary)),
        ],
      ),
      ),
    );
  }
}
