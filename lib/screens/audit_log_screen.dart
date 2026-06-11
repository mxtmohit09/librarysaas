import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/check_in_log.dart';

class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  String _search = '';
  String _actionFilter = 'all'; // 'all', 'active', 'completed'

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(logsStreamProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: logsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (logs) {
          final filtered = logs.where((log) {
            final matchSearch = _search.isEmpty ||
                log.studentName.toLowerCase().contains(_search.toLowerCase()) ||
                log.seatLabel.toLowerCase().contains(_search.toLowerCase()) ||
                log.checkedInByName.toLowerCase().contains(_search.toLowerCase());
            final matchAction = _actionFilter == 'all' ||
                (_actionFilter == 'active' && log.isActive) ||
                (_actionFilter == 'completed' && !log.isActive);
            return matchSearch && matchAction;
          }).toList();

          final todayLogs = logs.where((l) => l.checkInTime.day == DateTime.now().day).length;
          final overrides = logs
              .where((l) =>
                  l.checkedInByName.toLowerCase().contains('admin') ||
                  (l.checkedOutByName != null &&
                      l.checkedOutByName!.toLowerCase().contains('admin')))
              .length;

          return SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeader(logs.length, todayLogs)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // Search
                        TextField(
                          onChanged: (v) => setState(() => _search = v),
                          style: GoogleFonts.inter(fontSize: 14),
                          decoration: InputDecoration(
                            hintText: 'Search by student or seat…',
                            prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppTheme.textTertiary),
                            filled: true,
                            fillColor: AppTheme.surface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              borderSide: const BorderSide(color: AppTheme.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              borderSide: const BorderSide(color: AppTheme.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                              borderSide: const BorderSide(color: AppTheme.brandColor, width: 1.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Filters
                        Row(
                          children: [
                            _FilterChip(label: 'All', value: 'all', current: _actionFilter,
                                onTap: (v) => setState(() => _actionFilter = v)),
                            const SizedBox(width: 8),
                            _FilterChip(label: 'Active', value: 'active', current: _actionFilter,
                                onTap: (v) => setState(() => _actionFilter = v), color: AppTheme.success),
                            const SizedBox(width: 8),
                            _FilterChip(label: 'Completed', value: 'completed', current: _actionFilter,
                                onTap: (v) => setState(() => _actionFilter = v), color: AppTheme.info),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                // Log list
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: filtered.isEmpty
                      ? SliverToBoxAdapter(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(40),
                              child: Column(
                                children: [
                                  Icon(Icons.history_toggle_off_rounded, size: 48, color: AppTheme.textTertiary.withValues(alpha: 0.5)),
                                  const SizedBox(height: 12),
                                  Text('No logs found', style: GoogleFonts.inter(fontSize: 15, color: AppTheme.textTertiary)),
                                ],
                              ),
                            ),
                          ),
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (ctx, i) => _LogCard(log: filtered[i]),
                            childCount: filtered.length,
                          ),
                        ),
                ),
                // Summary cards
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryDarkCard(
                                label: 'TOTAL ACTIVITY TODAY',
                                value: todayLogs.toString(),
                                icon: Icons.trending_up_rounded,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SummaryDarkCard(
                                label: 'MANUAL OVERRIDES',
                                value: overrides.toString(),
                                icon: Icons.admin_panel_settings_rounded,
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
          );
        },
      ),
    );
  }

  Widget _buildHeader(int total, int today) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      color: AppTheme.surface,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Audit Logs',
                    style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, letterSpacing: -0.3)),
                const SizedBox(height: 2),
                Text('$total total events · $today today',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('Export'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.textSecondary,
              side: const BorderSide(color: AppTheme.border),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  final CheckInLog log;
  const _LogCard({required this.log});

  @override
  Widget build(BuildContext context) {
    final isActive = log.isActive;
    final initials = log.studentName.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
    final checkInStr = DateFormat('MMM d, h:mm a').format(log.checkInTime);
    final isOverride = log.checkedInByName != log.studentName;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.brandColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(initials.toUpperCase(),
                  style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(log.studentName,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                    ),
                    _ActionBadge(isActive: isActive),
                  ],
                ),
                const SizedBox(height: 3),
                Text('Seat ${log.seatLabel}',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.brandColor)),
                const SizedBox(height: 3),
                Text('In: $checkInStr',
                    style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
                if (!isActive && log.checkOutTime != null)
                  Text('Out: ${DateFormat('h:mm a').format(log.checkOutTime!)}',
                      style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
                if (isOverride) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.admin_panel_settings_rounded,
                          size: 11, color: AppTheme.warning),
                      const SizedBox(width: 3),
                      Text('By: ${log.checkedInByName}',
                          style: GoogleFonts.inter(fontSize: 10, color: AppTheme.warning, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBadge extends StatelessWidget {
  final bool isActive;
  const _ActionBadge({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive ? AppTheme.successLight : AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(
        isActive ? 'ACTIVE' : 'DONE',
        style: GoogleFonts.inter(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: isActive ? AppTheme.success : AppTheme.textTertiary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _SummaryDarkCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _SummaryDarkCard({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.textPrimary,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.inter(
                  fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white54, letterSpacing: 0.5)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(value,
                  style: GoogleFonts.inter(
                      fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
              Icon(icon, color: Colors.white24, size: 28),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label, value, current;
  final void Function(String) onTap;
  final Color? color;

  const _FilterChip({
    required this.label,
    required this.value,
    required this.current,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = current == value;
    final activeColor = color ?? AppTheme.brandColor;

    return GestureDetector(
      onTap: () => onTap(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? activeColor : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          border: Border.all(color: isActive ? activeColor : AppTheme.border),
          boxShadow: isActive ? AppTheme.cardShadow : [],
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isActive ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
