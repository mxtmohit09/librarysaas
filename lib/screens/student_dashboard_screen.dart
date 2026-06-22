import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/seat.dart';
import '../models/user_profile.dart';

class StudentDashboardScreen extends ConsumerStatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  ConsumerState<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends ConsumerState<StudentDashboardScreen> {
  bool _isLoading = false;

  Future<void> _handleCheckInOut(Seat seat, UserProfile user, bool isCheckingIn) async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      if (isCheckingIn) {
        await repo.checkIn(
          seatId: seat.id,
          studentId: user.id,
          studentName: user.name,
          studentPhone: user.phone,
          shift: 'Morning', // Default or could be selected
          checkedInByUserId: user.id,
        );
      } else {
        await repo.checkOut(
          seatId: seat.id,
          checkedOutByUserId: user.id,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);

    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppTheme.textSecondary),
            tooltip: 'Logout',
            onPressed: () {
              ref.read(libraryRepositoryProvider).logout();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: seatsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (allSeats) {
          // Find the seat assigned to this student
          final assignedSeat = allSeats.where((s) => s.assignedStudentId == user.id).firstOrNull;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Welcome back, ${user.name.split(' ').first}!',
                    style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    DateFormat('EEEE, MMMM d').format(DateTime.now()),
                    style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 48),

                  if (assignedSeat == null) ...[
                    // No seat assigned
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.event_seat_outlined, size: 64, color: AppTheme.textTertiary),
                          const SizedBox(height: 24),
                          Text(
                            'No Seat Assigned',
                            style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Please contact the librarian to assign you a seat.',
                            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Seat assigned
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Your Seat',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            assignedSeat.seatLabel,
                            style: GoogleFonts.inter(fontSize: 48, fontWeight: FontWeight.w900, color: AppTheme.brandColor),
                          ),
                          const SizedBox(height: 40),
                          
                          SizedBox(
                            width: double.infinity,
                            height: 64,
                            child: ElevatedButton(
                              onPressed: _isLoading 
                                  ? null 
                                  : () => _handleCheckInOut(assignedSeat, user, !assignedSeat.isOccupied),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: assignedSeat.isOccupied ? Colors.redAccent : AppTheme.brandColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
                              ),
                              child: _isLoading
                                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : Text(
                                      assignedSeat.isOccupied ? 'CHECK OUT' : 'CHECK IN',
                                      style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
