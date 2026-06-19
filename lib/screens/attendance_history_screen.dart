import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../models/check_in_log.dart';
import '../providers/providers.dart';

class AttendanceHistoryScreen extends ConsumerWidget {
  final List<dynamic>? preloadedLogs;

  const AttendanceHistoryScreen({super.key, this.preloadedLogs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<dynamic> userLogs = [];
    
    if (preloadedLogs != null) {
      userLogs = preloadedLogs!;
    } else {
      final logsAsync = ref.watch(logsStreamProvider);
      final user = ref.watch(authProvider);
      
      final allLogs = logsAsync.value ?? [];
      userLogs = allLogs.where((log) => log.studentId == user?.id).toList();
      userLogs.sort((a, b) => b.checkInTime.compareTo(a.checkInTime));
    }
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        centerTitle: false,
        title: Text(
          'Attendance History',
          style: GoogleFonts.inter(
              color: AppTheme.textPrimary, fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.5),
        ),
        iconTheme: const IconThemeData(color: AppTheme.textPrimary),
      ),
      body: userLogs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      shape: BoxShape.circle,
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Icon(Icons.history_rounded, size: 48, color: AppTheme.textTertiary.withValues(alpha: 0.5)),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'No History Yet',
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your check-ins and check-outs will appear here.',
                    style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 14),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: userLogs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (ctx, i) {
                final log = userLogs[i];
                final dateStr = DateFormat('MMM d, yyyy').format(log.checkInTime);
                final checkInStr = DateFormat('h:mm a').format(log.checkInTime);
                final checkOutStr = log.checkOutTime != null ? DateFormat('h:mm a').format(log.checkOutTime!) : 'Active Now';
                
                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                    boxShadow: AppTheme.cardShadow,
                    border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Left color bar
                          Container(
                            width: 6,
                            color: log.isActive ? AppTheme.success : AppTheme.surfaceVariant,
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(dateStr, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: log.isActive ? AppTheme.successLight : AppTheme.surfaceVariant.withValues(alpha: 0.5),
                                          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                                        ),
                                        child: Text(
                                          log.isActive ? 'ACTIVE' : 'COMPLETED',
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                            color: log.isActive ? AppTheme.success : AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppTheme.brandLight,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(Icons.chair_alt_rounded, size: 16, color: AppTheme.brandColor),
                                      ),
                                      const SizedBox(width: 12),
                                      Text('Seat ${log.seatLabel}',
                                          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _TimeBlock(
                                          label: 'CHECK-IN',
                                          time: checkInStr,
                                          icon: Icons.login_rounded,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Container(
                                        height: 40,
                                        width: 1,
                                        color: AppTheme.border,
                                        margin: const EdgeInsets.symmetric(horizontal: 16),
                                      ),
                                      Expanded(
                                        child: _TimeBlock(
                                          label: 'CHECK-OUT',
                                          time: checkOutStr,
                                          icon: Icons.logout_rounded,
                                          color: log.isActive ? AppTheme.textTertiary : AppTheme.textPrimary,
                                          isPending: log.isActive,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final Color color;
  final bool isPending;

  const _TimeBlock({
    required this.label,
    required this.time,
    required this.icon,
    required this.color,
    this.isPending = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textTertiary),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5)),
            const SizedBox(height: 2),
            Text(time, style: GoogleFonts.inter(fontSize: 14, fontWeight: isPending ? FontWeight.w500 : FontWeight.w700, color: color)),
          ],
        ),
      ],
    );
  }
}
