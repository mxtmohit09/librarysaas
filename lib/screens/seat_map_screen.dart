import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/seat.dart';
import '../models/user_profile.dart';
import '../models/library_config.dart';

class SeatMapScreen extends ConsumerStatefulWidget {
  final bool selectionMode;
  const SeatMapScreen({super.key, this.selectionMode = false});

  @override
  ConsumerState<SeatMapScreen> createState() => _SeatMapScreenState();
}

class _SeatMapScreenState extends ConsumerState<SeatMapScreen>
    with SingleTickerProviderStateMixin {
  bool _isFeeView = false;
  late TabController _tabController;
  String? _selectedFloorId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() => _isFeeView = _tabController.index == 1);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LibraryConfig config = ref.watch(libraryConfigStreamProvider).value ?? ref.watch(libraryConfigProvider);
    final user = ref.watch(authProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);
    final isAdmin = user?.role == 'admin';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: seatsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.brandColor),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (allSeats) {
          final floors = config.floors;
          final activeFloorId = _selectedFloorId ?? (floors.isNotEmpty ? floors.first.id : 'floor_1');
          final seats = allSeats.where((s) => s.floorId == activeFloorId).toList();

          final activeFloor = floors.firstWhere(
            (f) => f.id == activeFloorId,
            orElse: () => FloorPlan(
              id: activeFloorId,
              floorName: 'Floor',
              rows: 8,
              cols: 10,
            ),
          );

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeader(config, activeFloorId, isAdmin),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // ── Legend ──
                    _buildLegend(),
                    const SizedBox(height: 16),

                    // ── Seat Grid ──
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Column headers
                            _buildColumnHeaders(activeFloor),
                            const SizedBox(height: 8),
                            // Rows
                            ...List.generate(activeFloor.rows, (r) {
                              final rowLabel = r < 26 ? String.fromCharCode(65 + r) : 'R${r + 1}';
                              return _buildSeatRow(rowLabel, r, activeFloor, seats, isAdmin, user);
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 80),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: (!widget.selectionMode && user?.role == 'student')
          ? seatsAsync.whenOrNull(
              data: (seats) {
                final currentUser = user!;
                final assignedSeats = seats.where((s) => s.assignedStudentId == currentUser.id);
                final mySeat = assignedSeats.isNotEmpty ? assignedSeats.first : null;
                
                if (mySeat != null && mySeat.isOccupied && mySeat.currentStudentId == currentUser.id) {
                  return FloatingActionButton.extended(
                    onPressed: () async {
                      final repo = ref.read(libraryRepositoryProvider);
                      await repo.checkOut(seatId: mySeat.id, checkedOutByUserId: currentUser.id);
                    },
                    backgroundColor: AppTheme.error,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(
                      'Check Out (Seat ${mySeat.seatLabel})',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                  );
                } else if (mySeat != null && !mySeat.isOccupied) {
                   return FloatingActionButton.extended(
                    onPressed: () async {
                      final repo = ref.read(libraryRepositoryProvider);
                      await repo.checkIn(
                        seatId: mySeat.id,
                        studentId: currentUser.id,
                        studentName: currentUser.name,
                        studentPhone: currentUser.phone,
                        shift: 'full_day',
                        checkedInByUserId: currentUser.id,
                      );
                    },
                    backgroundColor: AppTheme.success,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.login_rounded),
                    label: Text(
                      'Check In (Seat ${mySeat.seatLabel})',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                  );
                } else {
                  return const SizedBox.shrink();
                }
              },
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildHeader(LibraryConfig config, String activeFloorId, bool isAdmin) {
    final floors = config.floors;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 0),
      color: AppTheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (widget.selectionMode) ...[
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                widget.selectionMode ? 'Select a Seat' : 'Real-time Seating',
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            widget.selectionMode ? 'Tap an empty seat to assign' : config.floor,
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
          ),
          
          if (floors.length > 1)
            Container(
              margin: const EdgeInsets.only(top: 16),
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: floors.map((f) {
                  final isSelected = activeFloorId == f.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.floorName),
                      selected: isSelected,
                      showCheckmark: false,
                      onSelected: (val) {
                        if (val) setState(() => _selectedFloorId = f.id);
                      },
                      selectedColor: AppTheme.brandColor,
                      backgroundColor: AppTheme.surfaceVariant,
                      labelStyle: GoogleFonts.inter(
                        color: isSelected ? Colors.white : AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            
          const SizedBox(height: 16),
          // Toggle (Admins Only)
          if (isAdmin)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Row(
                children: [
                  _ViewToggleBtn(
                    label: 'Status View',
                    isActive: !_isFeeView,
                    onTap: () {
                      _tabController.animateTo(0);
                      setState(() => _isFeeView = false);
                    },
                  ),
                  _ViewToggleBtn(
                    label: 'Fee View',
                    isActive: _isFeeView,
                    onTap: () {
                      _tabController.animateTo(1);
                      setState(() => _isFeeView = true);
                    },
                  ),
                ],
              ),
            ),
          if (isAdmin) const SizedBox(height: 16),
          const Divider(height: 1, color: AppTheme.border),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    final items = _isFeeView
        ? [
            _LegendItem(color: AppTheme.feePaid, label: 'Paid'),
            _LegendItem(color: AppTheme.feeDue, label: 'Due'),
            _LegendItem(color: AppTheme.feeInactive, label: 'Inactive', hasBorder: true),
          ]
        : [
            _LegendItem(color: AppTheme.seatEmpty, label: 'Empty', hasBorder: true),
            _LegendItem(color: AppTheme.seatAssigned, label: 'Assigned (Absent)'),
            _LegendItem(color: AppTheme.seatOccupied, label: 'Present'),
          ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.border),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: items
            .map((item) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: item.color,
                        shape: BoxShape.circle,
                        border: item.hasBorder
                            ? Border.all(color: AppTheme.border, width: 1.5)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.label,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ))
            .toList(),
      ),
    );
  }

  Widget _buildColumnHeaders(FloorPlan floor) {
    return Row(
      children: [
        const SizedBox(width: 32),
        ...List.generate(floor.cols, (c) => Container(
              width: 44,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text(
                  '${c + 1}',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textTertiary,
                  ),
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildSeatRow(
    String rowKey,
    int rowIndex,
    FloorPlan floor,
    List<Seat> seats,
    bool isAdmin,
    UserProfile? user,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text(
              rowKey,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          ...List.generate(floor.cols, (c) {
            final cellId = '$rowIndex-$c';
            final isBlockedInPlan = floor.blockedCells.contains(cellId);
            
            final dbSeat = seats.firstWhere(
              (s) => s.rowIndex == rowIndex && s.colIndex == c,
              orElse: () => Seat(
                id: '',
                floorId: floor.id,
                seatLabel: 'R${rowIndex + 1}C${c + 1}',
                rowIndex: rowIndex,
                colIndex: c,
                isBlocked: isBlockedInPlan,
                libraryId: floor.id,
              ),
            );

            final isBlocked = isBlockedInPlan || dbSeat.isBlocked;
            final seat = dbSeat.copyWith(isBlocked: isBlocked);

            return Container(
              width: 44,
              height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: _SeatWidget(
                seat: seat,
                isFeeView: _isFeeView,
                brandColor: ref.watch(libraryConfigProvider).brandColor,
                onTap: () {
                  if (isBlocked) return;
                  if (widget.selectionMode) {
                    if (!seat.isAssigned) {
                       Navigator.pop(context, seat);
                    } else {
                       ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                         content: const Text('This seat is not available.'),
                         backgroundColor: AppTheme.error,
                       ));
                    }
                  } else {
                    _showSeatBottomSheet(seat, isAdmin, user);
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showSeatBottomSheet(Seat seat, bool isAdmin, UserProfile? user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _SeatActionSheet(
        seat: seat,
        isAdmin: isAdmin,
        currentUser: user,
        isFeeView: _isFeeView,
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Single Seat Widget
// ─────────────────────────────────────────────
class _SeatWidget extends StatelessWidget {
  final Seat seat;
  final bool isFeeView;
  final VoidCallback onTap;
  final Color brandColor;

  const _SeatWidget({
    required this.seat,
    required this.isFeeView,
    required this.onTap,
    required this.brandColor,
  });

  Color get _color {
    if (isFeeView) {
      if (!seat.isAssigned && !seat.isBlocked) return AppTheme.feeInactive;
      if (seat.feesStatus == 'paid') return AppTheme.feePaid;
      if (seat.feesStatus == 'due') return AppTheme.feeDue;
      return AppTheme.feeInactive;
    }
    if (seat.isBlocked) return Colors.transparent;
    if (seat.isAssignedPresent) return AppTheme.seatOccupied;
    if (seat.isAssignedAbsent) return AppTheme.seatAssigned;
    return AppTheme.seatEmpty;
  }

  bool get _isEmpty => !seat.isAssigned && !seat.isBlocked;

  @override
  Widget build(BuildContext context) {
    if (seat.isBlocked) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(color: AppTheme.border.withValues(alpha: 0.3), width: 1),
          borderRadius: BorderRadius.circular(6),
        ),
      );
    }
    final color = _color;
    final isEmpty = _isEmpty && !isFeeView;

    Widget? child;
    if (isFeeView) {
      child = Icon(
        Icons.event_seat_rounded,
        color: (seat.isAssigned) ? Colors.white : AppTheme.textTertiary,
        size: 16,
      );
    } else {
      if (seat.isOccupied) {
        child = const Icon(Icons.person_rounded, color: Colors.white, size: 16);
      } else if (seat.isAssignedAbsent) {
        child = const Icon(Icons.event_seat_rounded, color: Colors.white, size: 16);
      } else {
        child = Icon(Icons.event_seat_rounded, color: brandColor, size: 16);
      }
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: isEmpty
              ? Border.all(color: AppTheme.seatEmptyBorder, width: 1.5)
              : null,
          boxShadow: isEmpty
              ? []
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Center(
          child: child,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Seat Action Bottom Sheet
// ─────────────────────────────────────────────
class _SeatActionSheet extends ConsumerStatefulWidget {
  final Seat seat;
  final bool isAdmin;
  final UserProfile? currentUser;
  final bool isFeeView;

  const _SeatActionSheet({required this.seat, required this.isAdmin, required this.currentUser, this.isFeeView = false});

  @override
  ConsumerState<_SeatActionSheet> createState() => _SeatActionSheetState();
}

class _SeatActionSheetState extends ConsumerState<_SeatActionSheet> {
  bool _isLoading = false;

  Future<void> _performAction(Future<void> Function() action) async {
    setState(() => _isLoading = true);
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seat = widget.seat;
    final repo = ref.read(libraryRepositoryProvider);
    final user = widget.currentUser;
    final users = ref.watch(usersStreamProvider).value ?? [];
    final currentOccupant = seat.assignedStudentId != null 
        ? users.cast<dynamic>().firstWhere((u) => u.id == seat.assignedStudentId, orElse: () => null) 
        : null;

    String statusLabel;
    Color statusColor;
    if (seat.isBlocked) {
      statusLabel = 'Blocked';
      statusColor = AppTheme.seatBlocked;
    } else if (seat.isAssigned) {
      if (widget.isAdmin || user?.id == seat.assignedStudentId) {
        final collegiateId = currentOccupant?.studentId;
        final displayName = '${seat.assignedStudentName ?? "Someone"}${collegiateId != null ? ' ($collegiateId)' : ''}';
        statusLabel = seat.isOccupied 
            ? 'Present: $displayName' 
            : 'Assigned to $displayName (Absent)';
      } else {
        statusLabel = 'Assigned';
      }
      statusColor = seat.isOccupied ? AppTheme.seatOccupied : AppTheme.seatAssigned;
    } else {
      statusLabel = 'Available';
      statusColor = AppTheme.success;
    }

    final checkInTime = seat.checkInTime != null
        ? DateFormat('h:mm a').format(seat.checkInTime!)
        : null;

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
          24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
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
          const SizedBox(height: 16),

          // Seat Info
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.event_seat_rounded, color: statusColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Seat ${seat.seatLabel}',
                      style: GoogleFonts.inter(
                          fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                    Text(
                      statusLabel,
                      style: GoogleFonts.inter(fontSize: 13, color: statusColor, fontWeight: FontWeight.w500),
                    ),
                    if (checkInTime != null)
                      Text(
                        'Since $checkInTime',
                        style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textTertiary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          if (_isLoading)
            const Center(child: CircularProgressIndicator(color: AppTheme.brandColor))
          else if (widget.isFeeView) ...[
            if (seat.isAssigned && currentOccupant != null) ...[
              if (currentOccupant.feesStatus == 'due') ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                  child: Text(
                    currentOccupant.membershipExpiryDate != null 
                      ? 'Fees pending for ${DateTime.now().difference(currentOccupant.membershipExpiryDate!).inDays} days'
                      : 'Fees are pending',
                    style: GoogleFonts.inter(color: AppTheme.error, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 8),
                _ActionButton(
                  icon: Icons.notifications_active_rounded,
                  label: 'Send In-App Notification',
                  color: AppTheme.brandColor,
                  onTap: () async {
                    Navigator.pop(context);
                    await repo.sendNotification(currentOccupant.id, 'Your library fees are pending. Please clear your dues as soon as possible.');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('In-App Notification sent to ${seat.assignedStudentName}')),
                      );
                    }
                  },
                ),
              ] else ...[
                 Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    "Fees are up to date.",
                    style: GoogleFonts.inter(color: AppTheme.success, fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
              ]
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  "No student assigned to this seat.",
                  style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 14),
                ),
              ),
            ]
          ] else ...[
            // Student Check-in (for their own seat)
            if (!seat.isBlocked && seat.isAssignedAbsent && user?.role == 'student' && user?.id == seat.assignedStudentId)
              _ActionButton(
                icon: Icons.login_rounded,
                label: 'Check In Here',
                color: AppTheme.brandColor,
                onTap: () => _performAction(() => repo.checkIn(
                      seatId: seat.id,
                      studentId: user!.id,
                      studentName: user.name,
                      studentPhone: user.phone,
                      shift: 'full_day',
                      checkedInByUserId: user.id,
                    )),
              ),

            if (seat.isAssignedPresent &&
                user?.role == 'student' &&
                seat.currentStudentId == user?.id)
              _ActionButton(
                icon: Icons.logout_rounded,
                label: 'Check Out',
                color: AppTheme.error,
                onTap: () => _performAction(() => repo.checkOut(
                      seatId: seat.id,
                      checkedOutByUserId: user!.id,
                    )),
              ),

            // Admin actions
            if (widget.isAdmin) ...[
              if (!seat.isBlocked && !seat.isAssigned)
                _ActionButton(
                  icon: Icons.person_add_rounded,
                  label: 'Assign Student',
                  color: AppTheme.brandColor,
                  onTap: () => _showAssignStudentSheet(),
                ),
              if (seat.isAssigned) ...[
                if (seat.isOccupied)
                  _ActionButton(
                    icon: Icons.logout_rounded,
                    label: 'Force Check Out',
                    color: AppTheme.warning,
                    onTap: () => _performAction(() => repo.checkOut(
                          seatId: seat.id,
                          checkedOutByUserId: user!.id,
                        )),
                  ),
                _ActionButton(
                  icon: Icons.swap_horiz_rounded,
                  label: 'Swap Seat',
                  color: AppTheme.info,
                  onTap: () => _showSwapSeatSheet(),
                ),
                _ActionButton(
                  icon: Icons.person_remove_rounded,
                  label: 'Unassign Student',
                  color: AppTheme.error,
                  filled: false,
                  onTap: () => _performAction(() => repo.unassignSeat(
                        seatId: seat.id,
                        adminUserId: user!.id,
                      )),
                ),
              ],
              const SizedBox(height: 8),
              _ActionButton(
                icon: seat.isBlocked ? Icons.lock_open_rounded : Icons.block_rounded,
                label: seat.isBlocked ? 'Unblock Seat' : 'Block Seat',
                color: seat.isBlocked ? AppTheme.success : AppTheme.error,
                filled: false,
                onTap: () => _performAction(() => repo.toggleSeatBlocked(seat.id, user!.id)),
              ),
            ],
          ],
        ],
      ),
    );
  }



  void _showAssignStudentSheet() async {
    Navigator.pop(context);
    final usersAsync = ref.read(usersStreamProvider);
    final students = (usersAsync.value ?? [])
        .where((u) => u.role == 'student')
        .toList();

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AssignStudentSheet(seat: widget.seat, students: students),
    );
  }

  void _showSwapSeatSheet() async {
    Navigator.pop(context);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _SwapSeatSheet(
        sourceSeat: widget.seat,
        adminUser: widget.currentUser!,
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: filled
            ? ElevatedButton.icon(
                onPressed: onTap,
                icon: Icon(icon, size: 18),
                label: Text(label),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  elevation: 0,
                  textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              )
            : OutlinedButton.icon(
                onPressed: onTap,
                icon: Icon(icon, size: 18),
                label: Text(label),
                style: OutlinedButton.styleFrom(
                  foregroundColor: color,
                  side: BorderSide(color: color.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Assign Student Sheet
// ─────────────────────────────────────────────
class _AssignStudentSheet extends ConsumerStatefulWidget {
  final Seat seat;
  final List<UserProfile> students;
  const _AssignStudentSheet({required this.seat, required this.students});

  @override
  ConsumerState<_AssignStudentSheet> createState() => _AssignStudentSheetState();
}

class _AssignStudentSheetState extends ConsumerState<_AssignStudentSheet> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(libraryRepositoryProvider);
    final admin = ref.read(authProvider);
    
    // Show all approved students for assignment
    final approvedStudents = widget.students.where((s) => s.isApproved).toList();
    
    final filtered = approvedStudents.where((s) {
      final q = _searchQuery.toLowerCase();
      return s.name.toLowerCase().contains(q) || s.phone.contains(q) || (s.studentId?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Assign to Seat ${widget.seat.seatLabel}',
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text('Select a student to assign permanently',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search by name, phone or ID...',
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('No students found', style: GoogleFonts.inter(color: AppTheme.textTertiary)),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: filtered.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
                itemBuilder: (ctx, i) {
                  final s = filtered[i];
                  final initials = s.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
                  
                  // Check if student already has a seat
                  final seats = ref.read(seatsStreamProvider).value ?? [];
                  final existingSeat = seats.cast<Seat?>().firstWhere((se) => se?.assignedStudentId == s.id, orElse: () => null);
                  
                  return ListTile(
                    leading: Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppTheme.brandColor, AppTheme.brandDark],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(child: Text(initials.toUpperCase(),
                          style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
                    ),
                    title: Text('${s.name}${s.studentId != null ? ' (${s.studentId})' : ''}', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.textPrimary)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.phone, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                        if (existingSeat != null)
                          Text('Already assigned to Seat ${existingSeat.seatLabel}', 
                            style: GoogleFonts.inter(fontSize: 11, color: AppTheme.warning, fontWeight: FontWeight.w500)),
                      ],
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: s.feesStatus == 'paid' ? AppTheme.successLight : AppTheme.errorLight,
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      ),
                      child: Text(s.feesStatus == 'paid' ? 'Paid' : 'Due',
                          style: GoogleFonts.inter(
                              fontSize: 11, fontWeight: FontWeight.w600,
                              color: s.feesStatus == 'paid' ? AppTheme.success : AppTheme.error)),
                    ),
                    onTap: existingSeat != null ? null : () async {
                      Navigator.pop(ctx);
                      try {
                        await repo.assignSeat(
                          seatId: widget.seat.id,
                          studentId: s.id,
                          studentName: s.name,
                          studentPhone: s.phone,
                          adminUserId: admin!.id,
                        );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Swap Seat Sheet
// ─────────────────────────────────────────────
class _SwapSeatSheet extends ConsumerStatefulWidget {
  final Seat sourceSeat;
  final UserProfile adminUser;
  const _SwapSeatSheet({required this.sourceSeat, required this.adminUser});

  @override
  ConsumerState<_SwapSeatSheet> createState() => _SwapSeatSheetState();
}

class _SwapSeatSheetState extends ConsumerState<_SwapSeatSheet> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(libraryRepositoryProvider);
    final seats = ref.watch(seatsStreamProvider).value ?? [];
    final users = ref.watch(usersStreamProvider).value ?? [];
    
    // Find all other assigned seats
    final otherAssignedSeats = seats.where((s) => s.isAssigned && s.id != widget.sourceSeat.id).toList();
    
    final filtered = otherAssignedSeats.where((s) {
      final q = _searchQuery.toLowerCase();
      final assignedUser = users.cast<dynamic>().firstWhere((u) => u.id == s.assignedStudentId, orElse: () => null);
      final collegiateId = assignedUser?.studentId ?? '';
      return (s.assignedStudentName?.toLowerCase().contains(q) ?? false) || 
             s.seatLabel.toLowerCase().contains(q) ||
             collegiateId.toLowerCase().contains(q);
    }).toList();

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Swap Seat ${widget.sourceSeat.seatLabel}',
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text('Select another assigned seat to swap',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search by name, ID or seat...',
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('No other assigned seats found', style: GoogleFonts.inter(color: AppTheme.textTertiary)),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: filtered.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.border),
                itemBuilder: (ctx, i) {
                  final s = filtered[i];
                  final assignedUser = users.cast<dynamic>().firstWhere((u) => u.id == s.assignedStudentId, orElse: () => null);
                  final collegiateId = assignedUser?.studentId;
                  
                  return ListTile(
                    leading: Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.brandLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(s.seatLabel,
                            style: GoogleFonts.inter(color: AppTheme.brandColor, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                    ),
                    title: Text('${s.assignedStudentName ?? 'Unknown'}${collegiateId != null ? ' ($collegiateId)' : ''}', 
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.textPrimary)),
                    subtitle: Text(s.assignedStudentPhone ?? '', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                    onTap: () async {
                      Navigator.pop(ctx);
                      try {
                        await repo.swapSeats(
                          seatId1: widget.sourceSeat.id,
                          seatId2: s.id,
                          adminUserId: widget.adminUser.id,
                        );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}


// ─────────────────────────────────────────────
//  Helper classes
// ─────────────────────────────────────────────
class _LegendItem {
  final Color color;
  final String label;
  final bool hasBorder;
  const _LegendItem({required this.color, required this.label, this.hasBorder = false});
}

class _ViewToggleBtn extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ViewToggleBtn({required this.label, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.brandColor : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            boxShadow: isActive ? AppTheme.cardShadow : [],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isActive ? Colors.white : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
