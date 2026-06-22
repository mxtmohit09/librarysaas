import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/subscription_plan.dart';

import '../providers/providers.dart';
import 'attendance_history_screen.dart';
import 'seat_selection_screen.dart';

class StudentProfileDetailScreen extends ConsumerStatefulWidget {
  final UserProfile student;
  const StudentProfileDetailScreen({super.key, required this.student});

  @override
  ConsumerState<StudentProfileDetailScreen> createState() => _StudentProfileDetailScreenState();
}

class _StudentProfileDetailScreenState extends ConsumerState<StudentProfileDetailScreen> {
  bool _isLoading = false;
  late UserProfile _currentStudent;

  @override
  void initState() {
    super.initState();
    _currentStudent = widget.student;
  }

  Future<void> _performAction(Future<void> Function() action) async {
    setState(() => _isLoading = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersStreamProvider);
    
    // Sync the student state from the global users list if it updates in database
    usersAsync.whenData((users) {
      final updated = users.firstWhere((u) => u.id == _currentStudent.id, orElse: () => _currentStudent);
      if (updated != _currentStudent) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _currentStudent = updated);
          }
        });
      }
    });

    final adminUser = ref.watch(authProvider);
    final isAdmin = adminUser?.role == 'admin';
    final seatsAsync = ref.watch(seatsStreamProvider);
    final seats = seatsAsync.value ?? [];

    final assignedSeat = seats.cast<Seat?>().firstWhere(
      (s) => s?.assignedStudentId == _currentStudent.id,
      orElse: () => null,
    );

    final logsAsync = ref.watch(logsStreamProvider);
    final logs = logsAsync.value ?? [];
    final studentLogs = logs.where((l) => l.studentId == _currentStudent.id).toList()
      ..sort((a, b) => b.checkInTime.compareTo(a.checkInTime));

    final initials = _currentStudent.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
    final isPaid = _currentStudent.feesStatus == 'paid';
    final isExpired = _currentStudent.membershipExpiryDate != null && _currentStudent.membershipExpiryDate!.isBefore(DateTime.now());

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        title: Text(
          'Student Profile',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18, color: AppTheme.textPrimary),
        ),
        actions: [
          if (isAdmin) ...[
            IconButton(
              icon: const Icon(Icons.password_rounded, color: AppTheme.brandDark),
              onPressed: () => _confirmRegeneratePassword(),
              tooltip: 'Regenerate Password',
            ),
            IconButton(
              icon: const Icon(Icons.edit_rounded, color: AppTheme.brandDark),
              onPressed: () => _showEditProfileDialog(),
              tooltip: 'Edit Profile',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
              onPressed: () => _confirmDeleteStudent(),
              tooltip: 'Delete Student',
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.brandColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── PROFILE HERO CARD ──
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                      boxShadow: AppTheme.cardShadow,
                      border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      children: [
                        // Avatar
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppTheme.brandColor,
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.brandColor.withValues(alpha: 0.2),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initials.toUpperCase(),
                              style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _currentStudent.name,
                          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        if (_currentStudent.studentId != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.brandLight,
                              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                            ),
                            child: Text(
                              'ID: ${_currentStudent.studentId}',
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.brandDark),
                            ),
                          ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                            border: Border.all(color: AppTheme.border.withValues(alpha: 0.4)),
                          ),
                          child: Column(
                            children: [
                              _buildInfoRow(Icons.phone_rounded, 'Phone', _currentStudent.phone),
                              const Divider(height: 16, color: AppTheme.border),
                              _buildInfoRow(Icons.mail_rounded, 'Email', _currentStudent.email),
                              if (_currentStudent.address != null && _currentStudent.address!.isNotEmpty) ...[
                                const Divider(height: 16, color: AppTheme.border),
                                _buildInfoRow(Icons.location_on_rounded, 'Address', _currentStudent.address!),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── QUICK COMMUNICATIONS ROW ──
                  Row(
                    children: [
                      Expanded(
                        child: _ActionIconButton(
                          icon: Icons.phone_forwarded_rounded,
                          label: 'Call',
                          color: AppTheme.brandColor,
                          onTap: () => launchUrl(Uri.parse('tel:+91${_currentStudent.phone}')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionIconButton(
                          icon: Icons.chat_rounded,
                          label: 'WhatsApp',
                          color: const Color(0xFF25D366),
                          onTap: () => _sendWhatsAppReminder(),
                        ),
                      ),
                      if (isAdmin) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ActionIconButton(
                            icon: Icons.notifications_active_rounded,
                            label: 'Notify',
                            color: AppTheme.warning,
                            onTap: () => _sendAppNotification(),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── MEMBERSHIP & FEE MANAGEMENT CARD ──
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                      boxShadow: AppTheme.cardShadow,
                      border: Border.all(
                        color: isPaid ? AppTheme.border.withValues(alpha: 0.5) : AppTheme.errorLight,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'MEMBERSHIP STATUS',
                              style: GoogleFonts.inter(
                                  fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isPaid ? AppTheme.successLight : AppTheme.errorLight,
                                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                              ),
                              child: Text(
                                isPaid ? (isExpired ? 'EXPIRED' : 'ACTIVE') : 'DUE',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: isPaid ? AppTheme.success : AppTheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Active Plan',
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textTertiary),
                                  ),
                                  Text(
                                    _currentStudent.subscriptionPlanName ?? 'No Active Plan',
                                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Expiry Date',
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textTertiary),
                                  ),
                                  Text(
                                    _currentStudent.membershipExpiryDate != null
                                        ? DateFormat('dd MMM yyyy').format(_currentStudent.membershipExpiryDate!)
                                        : 'N/A',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isExpired ? AppTheme.error : AppTheme.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: AppTheme.border),
                        const SizedBox(height: 16),
                        if (isAdmin) ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _showCollectionSheet(),
                              icon: const Icon(Icons.payments_rounded, size: 16),
                              label: const Text('Collect Fee'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.brandColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ] else ...[
                          if (isExpired || !isPaid)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppTheme.errorLight, borderRadius: BorderRadius.circular(8)),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, color: AppTheme.error, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Fees are overdue. Please contact library admin for payment.',
                                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            )
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── SEAT ASSIGNMENT CARD ──
                  Container(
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
                        Text(
                          'ASSIGNED SEAT',
                          style: GoogleFonts.inter(
                              fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 12),
                        if (assignedSeat != null) ...[
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppTheme.brandLight,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Icon(
                                    assignedSeat.seatType == 'cabin'
                                        ? Icons.table_restaurant_rounded
                                        : (assignedSeat.seatType == 'locker' ? Icons.lock_rounded : Icons.event_seat_rounded),
                                    color: AppTheme.brandColor,
                                    size: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Seat ${assignedSeat.seatLabel}',
                                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                    ),
                                    Text(
                                      'Type: ${assignedSeat.seatType.toUpperCase()}',
                                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: assignedSeat.isOccupied ? AppTheme.successLight : AppTheme.surfaceVariant,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  assignedSeat.isOccupied ? 'Checked In' : 'Absent',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: assignedSeat.isOccupied ? AppTheme.success : AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Divider(height: 1, color: AppTheme.border),
                          const SizedBox(height: 12),
                          if (isAdmin)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _swapSeat(adminUser!.id, assignedSeat),
                                    icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                                    label: const Text('Swap Seat'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.brandDark,
                                      side: const BorderSide(color: AppTheme.border),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _unassignSeat(adminUser!.id, assignedSeat),
                                    icon: const Icon(Icons.person_remove_rounded, size: 16),
                                    label: const Text('Unassign'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.error,
                                      side: BorderSide(color: AppTheme.error.withValues(alpha: 0.3)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ] else ...[
                          Row(
                            children: [
                              Icon(Icons.event_seat_outlined, color: AppTheme.textTertiary, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'No permanent seat assigned.',
                                  style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic),
                                ),
                              ),
                            ],
                          ),
                          if (isAdmin) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _assignSeat(adminUser!.id),
                                icon: const Icon(Icons.person_add_rounded, size: 16),
                                label: const Text('Assign Seat'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.brandDark,
                                  side: const BorderSide(color: AppTheme.border),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── FEE PAYMENT HISTORY ──
                  _buildFeeHistoryCard(),
                  const SizedBox(height: 16),

                  // ── ATTENDANCE LOGS LIST ──
                  Container(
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
                              'RECENT ATTENDANCE',
                              style: GoogleFonts.inter(
                                  fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textTertiary, letterSpacing: 0.5),
                            ),
                            if (studentLogs.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AttendanceHistoryScreen(preloadedLogs: studentLogs),
                                    ),
                                  );
                                },
                                child: Text(
                                  'View All',
                                  style: GoogleFonts.inter(
                                      fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.brandDark),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (studentLogs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No check-in history found.',
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic),
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: studentLogs.length.clamp(0, 3),
                            separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
                            itemBuilder: (context, index) {
                              final log = studentLogs[index];
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                child: Row(
                                  children: [
                                    Icon(
                                      log.isActive ? Icons.login_rounded : Icons.logout_rounded,
                                      size: 14,
                                      color: log.isActive ? AppTheme.success : AppTheme.textTertiary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Seat ${log.seatLabel}',
                                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                          ),
                                          Text(
                                            DateFormat('MMM d, h:mm a').format(log.checkInTime),
                                            style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      log.isActive ? 'Active' : 'Done',
                                      style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: log.isActive ? AppTheme.success : AppTheme.textTertiary,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  const SizedBox(height: 48),
                ],
              ),
            ),
    );
  }

  Widget _buildFeeHistoryCard() {
    final feePaymentsAsync = ref.watch(feePaymentsStreamProvider(_currentStudent.id));
    return Container(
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
              debugPrint('Error loading fee history: $err');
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
                itemCount: payments.length.clamp(0, 5),
                separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
                itemBuilder: (context, index) {
                  final payment = payments[index];
                  final formattedDate = DateFormat('dd MMM yyyy, h:mm a').format(payment.paidDate);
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
                                payment.requestedAt != null
                                    ? 'Req: ${DateFormat('dd MMM yyyy, h:mm a').format(payment.requestedAt!)}\nAppr: $formattedDate • By ${payment.collectedBy}'
                                    : '$formattedDate • By ${payment.collectedBy}',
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
    );
  }

  // ── OPERATIONS ──

  Future<void> _sendWhatsAppReminder() async {
    final expiryDate = _currentStudent.membershipExpiryDate ?? _currentStudent.joinedDate.add(const Duration(days: 30));
    final expiry = DateFormat('dd/MM/yyyy').format(expiryDate);
    final msg = "Hello ${_currentStudent.name},\n\nThis is a gentle reminder that your library membership fees are due (Expiry Date: $expiry). Please clear the dues to continue using the library services. Thank you!";
    final encodedMsg = Uri.encodeComponent(msg);
    final url = Uri.parse('https://wa.me/91${_currentStudent.phone}?text=$encodedMsg');
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch WhatsApp. Is it installed?')),
        );
      }
    }
  }

  Future<void> _sendAppNotification() async {
    final repo = ref.read(libraryRepositoryProvider);
    await _performAction(() => repo.sendNotification(
          _currentStudent.id,
          'Your library fees are pending. Please clear your dues as soon as possible.',
        ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Notification sent to ${_currentStudent.name}')),
      );
    }
  }



  void _showFeeCollectedDialog(BuildContext context, String studentName, double amount, int daysAdded) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        backgroundColor: AppTheme.surface,
        icon: const Icon(
          Icons.check_circle_rounded,
          color: AppTheme.success,
          size: 48,
        ),
        title: Text(
          'Fee Collected',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AppTheme.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Successfully collected fee for $studentName.',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.successLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Column(
                children: [
                  Text(
                    'Amount Paid',
                    style: GoogleFonts.inter(fontSize: 11, color: AppTheme.success, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '₹${amount.toStringAsFixed(0)}',
                    style: GoogleFonts.inter(fontSize: 24, color: AppTheme.success, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Membership extended by $daysAdded days',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
              ),
              child: const Text('OK'),
            ),
          ),
        ],
      ),
    );
  }

  void _showCollectionSheet() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _LocalFeeCollectionSheet(student: _currentStudent),
    );

    if (result != null && mounted) {
      final double amountPaid = result['amountPaid'];
      final int daysAdded = result['daysAdded'];
      _showFeeCollectedDialog(context, _currentStudent.name, amountPaid, daysAdded);
    }
  }

  // ── SEAT OPERATIONS ──

  Future<void> _assignSeat(String adminId) async {
    final Seat? seat = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SeatSelectionScreen()),
    );

    if (seat != null) {
      final repo = ref.read(libraryRepositoryProvider);
      await _performAction(() => repo.assignSeat(
            seatId: seat.id,
            studentId: _currentStudent.id,
            studentName: _currentStudent.name,
            studentPhone: _currentStudent.phone,
            adminUserId: adminId,
          ));
    }
  }

  Future<void> _unassignSeat(String adminId, Seat seat) async {
    final repo = ref.read(libraryRepositoryProvider);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unassign Seat'),
        content: Text('Are you sure you want to remove Seat ${seat.seatLabel} from ${_currentStudent.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            child: const Text('Unassign'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _performAction(() => repo.unassignSeat(seatId: seat.id, adminUserId: adminId));
    }
  }

  Future<void> _swapSeat(String adminId, Seat seat) async {
    // Show swap dialog
    final repo = ref.read(libraryRepositoryProvider);
    final seats = ref.read(seatsStreamProvider).value ?? [];
    final otherAssigned = seats.where((s) => s.isAssigned && s.id != seat.id).toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            Text('Swap Seat ${seat.seatLabel}', style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Select another assigned seat to swap with', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            if (otherAssigned.isEmpty)
              Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('No other assigned seats available', style: GoogleFonts.inter(color: AppTheme.textTertiary))))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: otherAssigned.length,
                  itemBuilder: (context, i) {
                    final otherSeat = otherAssigned[i];
                    return ListTile(
                      title: Text('Seat ${otherSeat.seatLabel} - ${otherSeat.assignedStudentName}', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text(otherSeat.assignedStudentPhone ?? '', style: GoogleFonts.inter(fontSize: 12)),
                      trailing: const Icon(Icons.swap_horiz_rounded, color: AppTheme.brandColor),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _performAction(() => repo.swapSeats(
                              seatId1: seat.id,
                              seatId2: otherSeat.id,
                              adminUserId: adminId,
                            ));
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── EDIT PROFILE OPERATION ──

  void _showEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _currentStudent.name);
    final phoneCtrl = TextEditingController(text: _currentStudent.phone);
    final studentIdCtrl = TextEditingController(text: _currentStudent.studentId ?? '');
    final addressCtrl = TextEditingController(text: _currentStudent.address ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Profile Details', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel('Full Name'),
              _buildDialogField(nameCtrl, 'John Doe'),
              const SizedBox(height: 12),
              _buildFieldLabel('Phone Number'),
              _buildDialogField(phoneCtrl, '9876543210', keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              _buildFieldLabel('Collegiate ID'),
              _buildDialogField(studentIdCtrl, 'STU-26012'),
              const SizedBox(height: 12),
              _buildFieldLabel('Address'),
              _buildDialogField(addressCtrl, '123 Main St, City'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final phone = phoneCtrl.text.trim();
              final studentId = studentIdCtrl.text.trim();
              final address = addressCtrl.text.trim();

              if (name.isEmpty || phone.isEmpty) return;

              Navigator.pop(ctx);

              await _performAction(() async {
                final repo = ref.read(libraryRepositoryProvider);
                await repo.updateStudentProfile(
                  studentId: _currentStudent.id,
                  name: name,
                  phone: phone,
                  address: address.isEmpty ? null : address,
                  collegiateId: studentId.isEmpty ? null : studentId,
                );
              });
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandColor, foregroundColor: Colors.white),
            child: const Text('Save Details'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.brandColor),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.textTertiary,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
    );
  }

  Widget _buildDialogField(TextEditingController controller, String hint, {TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppTheme.surfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      ),
    );
  }

  // ── DELETE OPERATION ──

  Future<void> _confirmDeleteStudent() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${_currentStudent.name}?', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to permanently delete this student profile? '
          'This will remove all their active and permanent seats and clear their attendance logs. '
          'This action is irreversible.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error, foregroundColor: Colors.white),
            child: const Text('Delete Student'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _performAction(() async {
        final repo = ref.read(libraryRepositoryProvider);
        await repo.deleteStudent(_currentStudent.id);
        if (mounted) {
          Navigator.pop(context); // Go back to student directory
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Student profile deleted.'), backgroundColor: AppTheme.brandDark),
          );
        }
      });
    }
  }

  // ── REGENERATE PASSWORD OPERATION ──

  Future<void> _confirmRegeneratePassword() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Regenerate Password', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to generate a new password for ${_currentStudent.name}? '
          'This will immediately revoke their current password and force them to set a new one on their next login.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandColor, foregroundColor: Colors.white),
            child: const Text('Generate New Password'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _regeneratePassword();
    }
  }

  Future<void> _regeneratePassword() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      final newPassword = await repo.regeneratePassword(_currentStudent.id, _currentStudent.name);
      
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
            backgroundColor: AppTheme.surface,
            icon: const Icon(Icons.password_rounded, color: AppTheme.success, size: 48),
            title: Text(
              'Password Regenerated',
              style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 18, color: AppTheme.textPrimary),
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'A new secure password has been generated for ${_currentStudent.name}.',
                  style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('New Password:', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.textPrimary)),
                      const SizedBox(height: 8),
                      SelectableText(
                        newPassword,
                        style: GoogleFonts.inter(fontSize: 20, color: AppTheme.brandColor, fontWeight: FontWeight.w800, letterSpacing: 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Please share this password securely. They will be required to change it upon login.',
                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary, fontStyle: FontStyle.italic),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.brandColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  ),
                  child: const Text('OK'),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to regenerate password: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

class _ActionIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionIconButton({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            Text(
              label,
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

// ── LOCAL FEE COLLECTION BOTTOM SHEET ──

class _LocalFeeCollectionSheet extends ConsumerStatefulWidget {
  final UserProfile student;
  const _LocalFeeCollectionSheet({required this.student});

  @override
  ConsumerState<_LocalFeeCollectionSheet> createState() => _LocalFeeCollectionSheetState();
}

class _LocalFeeCollectionSheetState extends ConsumerState<_LocalFeeCollectionSheet> {
  final TextEditingController _amountController = TextEditingController();
  bool _isLoading = false;
  double _defaultFee = 0;
  SubscriptionPlan? _selectedPlan;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.student;
    final config = ref.watch(libraryConfigProvider);
    final plansAsync = ref.watch(subscriptionPlansStreamProvider);
    final plans = plansAsync.value ?? [];
    
    final seatsAsync = ref.watch(seatsStreamProvider);
    final seats = seatsAsync.value ?? [];
    final studentSeat = seats.cast<Seat?>().firstWhere(
      (s) => s?.assignedStudentId == student.id,
      orElse: () => null,
    );
    final seatType = studentSeat?.seatType ?? 'normal';
    final baseMonthlyPrice = seatType == 'cabin'
        ? config.monthlyFeeCabin
        : (seatType == 'locker' ? config.monthlyFeeLocker : config.monthlyFee);

    final studentPlan = plans.firstWhere(
      (p) => p.id == student.subscriptionPlanId,
      orElse: () => SubscriptionPlan(id: '', libraryId: '', name: '', price: 0, durationDays: 30),
    );

    if (_selectedPlan == null && studentPlan.id.isNotEmpty) {
      _selectedPlan = studentPlan;
    }

    _defaultFee = _selectedPlan != null ? _selectedPlan!.price : baseMonthlyPrice;
        
    if (_amountController.text.isEmpty && _defaultFee > 0) {
      _amountController.text = _defaultFee.toStringAsFixed(0);
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 24),
          Text(
            'Collect Fee',
            style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'For ${student.name}',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 24),

          // Subscription Plans Chips
          if (plans.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: plans.map((plan) {
                final isSelected = _selectedPlan?.id == plan.id;
                return ChoiceChip(
                  label: Text('${plan.name} (₹${plan.price.toStringAsFixed(0)})'),
                  selected: isSelected,
                  showCheckmark: false,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? Colors.white : AppTheme.brandDark,
                  ),
                  backgroundColor: AppTheme.brandLight,
                  selectedColor: AppTheme.brandColor,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedPlan = plan;
                        _amountController.text = plan.price.toStringAsFixed(0);
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],

          Text(
            'Amount (₹)',
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppTheme.brandColor),
            decoration: InputDecoration(
              prefixText: '₹ ',
              prefixStyle: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppTheme.brandColor),
              filled: true,
              fillColor: AppTheme.surfaceVariant,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 24),
          
          ElevatedButton(
            onPressed: _isLoading ? null : _submit,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: AppTheme.brandColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              elevation: 0,
            ),
            child: _isLoading 
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text('Confirm Payment', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final amtText = _amountController.text.trim();
    if (amtText.isEmpty) return;
    
    final amountPaid = double.tryParse(amtText) ?? _defaultFee;
    final repo = ref.read(libraryRepositoryProvider);
    final adminId = ref.read(authProvider)?.id ?? '';
    final config = ref.read(libraryConfigProvider);
    
    final seats = ref.read(seatsStreamProvider).value ?? [];
    final studentSeat = seats.cast<Seat?>().firstWhere(
      (s) => s?.assignedStudentId == widget.student.id,
      orElse: () => null,
    );
    final seatType = studentSeat?.seatType ?? 'normal';
    final baseMonthlyPrice = seatType == 'cabin'
        ? config.monthlyFeeCabin
        : (seatType == 'locker' ? config.monthlyFeeLocker : config.monthlyFee);

    setState(() => _isLoading = true);
    try {
      await repo.collectFee(
        widget.student.id, 
        adminId, 
        amountPaid, 
        baseMonthlyPrice,
        newPlanId: _selectedPlan?.id,
        newPlanName: _selectedPlan?.name,
      );
      // Force Riverpod streams to reload immediately
      ref.invalidate(feePaymentsStreamProvider(widget.student.id));
      ref.invalidate(usersStreamProvider);

      if (mounted) {
        final daysAdded = (_selectedPlan != null && _selectedPlan!.price > 0)
            ? ((amountPaid / _selectedPlan!.price) * _selectedPlan!.durationDays).round()
            : (baseMonthlyPrice > 0 ? ((amountPaid / baseMonthlyPrice) * 30).round() : 30);
            
        Navigator.pop(context, {
          'amountPaid': amountPaid,
          'daysAdded': daysAdded,
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
