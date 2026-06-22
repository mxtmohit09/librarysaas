import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/seat.dart';
import '../models/user_profile.dart';
import '../models/library_config.dart';
import 'student_profile_detail_screen.dart';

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
                        border: Border.all(color: AppTheme.border),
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
      floatingActionButton: _buildFAB(user, isAdmin, seatsAsync),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildHeader(LibraryConfig config, String activeFloorId, bool isAdmin) {
    final floors = config.floors;
    return Container(
      decoration: const BoxDecoration(color: AppTheme.brandDark),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (widget.selectionMode) ...[
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Text(
                    widget.selectionMode ? 'Select a Seat' : 'Seat Map',
                    style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                widget.selectionMode ? 'Tap an empty seat to assign it' : config.floor,
                style: GoogleFonts.inter(fontSize: 13, color: const Color(0xCCFFFFFF)),
              ),

              if (floors.length > 1)
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: floors.map((f) {
                      final isSelected = activeFloorId == f.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedFloorId = f.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white : const Color(0x26FFFFFF),
                              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                              border: Border.all(color: const Color(0x4DFFFFFF)),
                            ),
                            child: Text(
                              f.floorName,
                              style: GoogleFonts.inter(
                                color: isSelected ? AppTheme.brandColor : Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

              const SizedBox(height: 14),
              // Toggle (Admins Only)
              if (isAdmin) ...[
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0x26FFFFFF),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ViewToggleBtn(
                        label: 'Live Status',
                        isActive: !_isFeeView,
                        onTap: () {
                          _tabController.animateTo(0);
                          setState(() => _isFeeView = false);
                        },
                      ),
                      _ViewToggleBtn(
                        label: 'Fee Status',
                        isActive: _isFeeView,
                        onTap: () {
                          _tabController.animateTo(1);
                          setState(() => _isFeeView = true);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    final List<_LegendItem> items;
    if (widget.selectionMode) {
      items = [
        const _LegendItem(
          color: AppTheme.brandLight,
          label: 'Available (Normal)',
          borderColor: AppTheme.brandColor,
          icon: Icons.event_seat_rounded,
          iconColor: AppTheme.brandColor,
        ),
        const _LegendItem(
          color: AppTheme.accentLight,
          label: 'Available (Cabin)',
          borderColor: AppTheme.accent,
          icon: Icons.table_restaurant_rounded,
          iconColor: AppTheme.accent,
        ),
        const _LegendItem(
          color: AppTheme.warningLight,
          label: 'Available (Locker)',
          borderColor: AppTheme.warning,
          icon: Icons.lock_rounded,
          iconColor: AppTheme.warning,
        ),
        const _LegendItem(
          color: AppTheme.surfaceVariant,
          label: 'Unavailable',
          borderColor: AppTheme.border,
          icon: Icons.event_seat_rounded,
          iconColor: AppTheme.textTertiary,
        ),
      ];
    } else if (_isFeeView) {
      items = [
        const _LegendItem(
          color: AppTheme.feePaid, 
          label: 'Paid',
        ),
        const _LegendItem(
          color: AppTheme.feeDue, 
          label: 'Due',
        ),
        const _LegendItem(
          color: AppTheme.feeInactive, 
          label: 'Inactive', 
          borderColor: AppTheme.border,
        ),
      ];
    } else {
      items = [
        const _LegendItem(
          color: Colors.transparent,
          label: 'Not Present / Empty',
          borderColor: AppTheme.border,
          icon: Icons.event_seat_rounded,
          iconColor: AppTheme.textTertiary,
        ),
        const _LegendItem(
          color: AppTheme.seatOccupied,
          label: 'Present',
          borderColor: AppTheme.seatOccupied,
          icon: Icons.event_seat_rounded,
          iconColor: Colors.white,
        ),
      ];
    }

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
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: item.color,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: item.borderColor ?? item.color,
                          width: 1.2,
                        ),
                      ),
                      child: item.icon != null
                          ? Center(
                              child: Icon(
                                item.icon,
                                size: 10,
                                color: item.iconColor,
                              ),
                            )
                          : null,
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
              width: 48,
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
              orElse: () {
                int seatNum = 1;
                for (int r = 0; r <= rowIndex; r++) {
                  final maxCol = (r == rowIndex) ? c : floor.cols;
                  for (int col = 0; col < maxCol; col++) {
                    if (!floor.blockedCells.contains('$r-$col')) {
                      seatNum++;
                    }
                  }
                }
                return Seat(
                  id: '',
                  floorId: floor.id,
                  seatLabel: isBlockedInPlan ? 'Blocked' : '$seatNum',
                  rowIndex: rowIndex,
                  colIndex: c,
                  isBlocked: isBlockedInPlan,
                  libraryId: floor.id,
                );
              },
            );

            final isBlocked = isBlockedInPlan || dbSeat.isBlocked;
            final seat = dbSeat.copyWith(isBlocked: isBlocked);

            return Container(
              width: 48,
              height: 48,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: _SeatWidget(
                seat: seat,
                isFeeView: _isFeeView,
                selectionMode: widget.selectionMode,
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
                    if (_isFeeView) {
                      _showSeatBottomSheet(seat, isAdmin, user, isLiveStatusView: false);
                    } else {
                      if (seat.isAssigned) {
                        _showSeatBottomSheet(seat, isAdmin, user, isLiveStatusView: true);
                      }
                    }
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showSeatBottomSheet(Seat seat, bool isAdmin, UserProfile? user, {required bool isLiveStatusView}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _SeatActionSheet(
        seat: seat,
        isAdmin: isAdmin,
        currentUser: user,
        isFeeView: _isFeeView,
        isLiveStatusView: isLiveStatusView,
      ),
    );
  }

  void _confirmCheckoutAll(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check Out All Students?'),
        content: const Text('This will log out all currently checked-in students from their seats. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(context);
              final user = ref.read(authProvider);
              if (user != null) {
                try {
                  await ref.read(libraryRepositoryProvider).checkoutAll(user.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('All students have been checked out.')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
                    );
                  }
                }
              }
            },
            child: const Text('Yes, Check Out All'),
          ),
        ],
      ),
    );
  }

  Widget? _buildFAB(UserProfile? user, bool isAdmin, AsyncValue<List<Seat>> seatsAsync) {
    if (widget.selectionMode) return null;
    if (isAdmin) {
      if (_isFeeView) return null;
      return FloatingActionButton.extended(
        onPressed: () => _confirmCheckoutAll(context),
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.error,
        icon: const Icon(Icons.clear_all_rounded),
        label: Text(
          'Clear All Check-ins',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      );
    }
    if (user?.role == 'student') {
      return seatsAsync.whenOrNull(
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
      );
    }
    return null;
  }
}

// ─────────────────────────────────────────────
//  Single Seat Widget
// ─────────────────────────────────────────────
class _SeatWidget extends StatelessWidget {
  final Seat seat;
  final bool isFeeView;
  final bool selectionMode;
  final VoidCallback onTap;
  final Color brandColor;

  const _SeatWidget({
    required this.seat,
    required this.isFeeView,
    required this.selectionMode,
    required this.onTap,
    required this.brandColor,
  });

  @override
  Widget build(BuildContext context) {
    if (seat.isBlocked) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(color: AppTheme.border.withValues(alpha: 0.2), width: 1),
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    final isCabin = seat.seatType == 'cabin';
    final isLocker = seat.seatType == 'locker';

    final Color bgColor;
    final Color borderColor;
    final Color textColor;
    final Color iconColor;
    final IconData iconData;
    final List<BoxShadow> shadow;

    // Define the type icon (show correct icons in all modes)
    final typeIcon = isCabin
        ? Icons.table_restaurant_rounded
        : (isLocker ? Icons.lock_rounded : Icons.event_seat_rounded);

    if (selectionMode) {
      if (seat.isAssigned) {
        // Unavailable (Assigned/Occupied)
        bgColor = AppTheme.surfaceVariant;
        borderColor = AppTheme.border;
        textColor = AppTheme.textTertiary;
        iconColor = AppTheme.textTertiary;
        iconData = typeIcon;
        shadow = [];
      } else {
        // Available (based on type)
        if (isCabin) {
          bgColor = AppTheme.accentLight;
          borderColor = AppTheme.accent;
          textColor = AppTheme.accent;
          iconColor = AppTheme.accent;
        } else if (isLocker) {
          bgColor = AppTheme.warningLight;
          borderColor = AppTheme.warning;
          textColor = AppTheme.warningDark;
          iconColor = AppTheme.warning;
        } else {
          bgColor = AppTheme.brandLight;
          borderColor = AppTheme.brandColor;
          textColor = AppTheme.brandDark;
          iconColor = AppTheme.brandColor;
        }
        iconData = typeIcon;
        shadow = [
          BoxShadow(
            color: borderColor.withValues(alpha: 0.15),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ];
      }
    } else if (isFeeView) {
      if (!seat.isAssigned) {
        bgColor = Colors.transparent;
        borderColor = AppTheme.border;
        textColor = AppTheme.textSecondary;
        iconColor = AppTheme.textTertiary;
        iconData = typeIcon;
        shadow = [];
      } else {
        final isPaid = seat.feesStatus == 'paid';
        bgColor = isPaid ? AppTheme.feePaid : AppTheme.feeDue;
        borderColor = bgColor;
        textColor = Colors.white;
        iconColor = Colors.white;
        iconData = typeIcon;
        shadow = [
          BoxShadow(
            color: bgColor.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ];
      }
    } else {
      final bool isPresent = seat.isOccupied;
      if (isPresent) {
        bgColor = AppTheme.seatOccupied;
        borderColor = AppTheme.seatOccupied;
        textColor = Colors.white;
        iconColor = Colors.white;
        iconData = typeIcon;
        shadow = [
          BoxShadow(
            color: AppTheme.seatOccupied.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ];
      } else {
        bgColor = Colors.transparent;
        borderColor = AppTheme.border;
        textColor = AppTheme.textSecondary;
        iconColor = AppTheme.textTertiary;
        iconData = typeIcon;
        shadow = [];
      }
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: borderColor,
            width: 1.5,
          ),
          boxShadow: shadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              iconData,
              color: iconColor,
              size: 14,
            ),
            const SizedBox(height: 2),
            Text(
              seat.seatLabel,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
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
  final bool isLiveStatusView;

  const _SeatActionSheet({
    required this.seat,
    required this.isAdmin,
    required this.currentUser,
    this.isFeeView = false,
    this.isLiveStatusView = false,
  });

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

  String _formatShift(String? shift) {
    if (shift == null) return 'N/A';
    switch (shift.toLowerCase()) {
      case 'morning':
        return 'Morning Shift';
      case 'evening':
        return 'Evening Shift';
      case 'full_day':
        return 'Full Day Shift';
      default:
        return shift;
    }
  }

  Widget _buildDetailTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.brandColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.brandColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textTertiary,
                    letterSpacing: 0.2,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seat = widget.seat;
    final repo = ref.read(libraryRepositoryProvider);
    final user = widget.currentUser;
    final users = ref.watch(usersStreamProvider).value ?? [];

    if (widget.isLiveStatusView) {
      final targetUserId = seat.isOccupied ? seat.currentStudentId : seat.assignedStudentId;
      final liveOccupant = targetUserId != null 
          ? users.cast<dynamic>().firstWhere((u) => u.id == targetUserId, orElse: () => null) 
          : null;
      final studentName = seat.isOccupied 
          ? (seat.currentStudentName ?? 'Someone') 
          : (seat.assignedStudentName ?? liveOccupant?.name ?? 'Someone');
      final studentPhone = seat.isOccupied 
          ? (seat.currentStudentPhone ?? 'N/A') 
          : (seat.assignedStudentPhone ?? liveOccupant?.phone ?? 'N/A');
      final collegiateId = liveOccupant?.studentId;
      final checkInTimeStr = seat.checkInTime != null
          ? DateFormat('h:mm a').format(seat.checkInTime!)
          : null;
      final initials = studentName.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();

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
            const SizedBox(height: 20),
            
            // Header with Avatar and Student Details
            Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.brandColor, AppTheme.brandDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.brandColor.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Center(
                    child: Text(
                      initials.toUpperCase(),
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studentName,
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (seat.isOccupied ? AppTheme.success : AppTheme.textTertiary).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          seat.isOccupied ? 'Live Sitting' : 'Absent',
                          style: GoogleFonts.inter(
                            color: seat.isOccupied ? AppTheme.success : AppTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 20),
            const Divider(color: AppTheme.border, height: 1),
            const SizedBox(height: 12),
            
            // Detail Rows
            _buildDetailTile(Icons.event_seat_rounded, 'Seat Details', 'Seat ${seat.seatLabel} (${seat.seatType.toUpperCase()})'),
            if (collegiateId != null && collegiateId.isNotEmpty)
              _buildDetailTile(Icons.badge_rounded, 'Student ID', collegiateId),
            _buildDetailTile(Icons.phone_rounded, 'Phone Number', studentPhone),
            if (checkInTimeStr != null)
              _buildDetailTile(Icons.access_time_filled_rounded, 'Check-in Time', checkInTimeStr),
            if (seat.shift != null)
              _buildDetailTile(Icons.schedule_rounded, 'Shift', _formatShift(seat.shift)),
              
            const SizedBox(height: 12),
            if (widget.isAdmin && liveOccupant != null) ...[
              _ActionButton(
                icon: Icons.account_circle_rounded,
                label: 'View Student Profile',
                color: AppTheme.brandDark,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentProfileDetailScreen(student: liveOccupant as UserProfile),
                    ),
                  );
                },
              ),
              if (seat.isOccupied)
                _ActionButton(
                  icon: Icons.logout_rounded,
                  label: 'Check Out Student',
                  color: AppTheme.warning,
                  onTap: () => _performAction(() => repo.checkOut(
                        seatId: seat.id,
                        checkedOutByUserId: user!.id,
                      )),
                )
              else
                _ActionButton(
                  icon: Icons.login_rounded,
                  label: 'Check In Student',
                  color: AppTheme.success,
                  onTap: () => _performAction(() => repo.checkIn(
                        seatId: seat.id,
                        studentId: targetUserId!,
                        studentName: studentName,
                        studentPhone: studentPhone,
                        shift: 'full_day',
                        checkedInByUserId: user!.id,
                      )),
                ),
            ],
          ],
        ),
      );
    }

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
          else ...[
            if (seat.isAssigned) ...[
              if (currentOccupant != null) ...[
                if (currentOccupant.feesStatus == 'due') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.error.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppTheme.error, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            currentOccupant.membershipExpiryDate != null 
                              ? 'Fees pending for ${DateTime.now().difference(currentOccupant.membershipExpiryDate!).inDays} days'
                              : 'Fees are pending',
                            style: GoogleFonts.inter(
                              color: AppTheme.error,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _ActionButton(
                    icon: Icons.notifications_active_rounded,
                    label: 'Send In-App Notification',
                    color: AppTheme.brandColor,
                    onTap: () async {
                      Navigator.pop(context);
                      await repo.sendNotification(
                        currentOccupant.id,
                        'Your library fees are pending. Please clear your dues as soon as possible.',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('In-App Notification sent to ${seat.assignedStudentName}')),
                        );
                      }
                    },
                  ),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.success.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline_rounded, color: AppTheme.success, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Fees are up to date.",
                            style: GoogleFonts.inter(
                              color: AppTheme.success,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],

              if (widget.isAdmin) ...[
                if (currentOccupant != null)
                  _ActionButton(
                    icon: Icons.account_circle_rounded,
                    label: 'View Student Profile',
                    color: AppTheme.brandDark,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentProfileDetailScreen(student: currentOccupant as UserProfile),
                        ),
                      );
                    },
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
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppTheme.textTertiary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Text(
                  "No student assigned to this seat.",
                  style: GoogleFonts.inter(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (widget.isAdmin && !seat.isBlocked) ...[
                const SizedBox(height: 12),
                _ActionButton(
                  icon: Icons.person_add_rounded,
                  label: 'Assign Student',
                  color: AppTheme.brandColor,
                  onTap: () => _showAssignStudentSheet(),
                ),
              ],
            ],

            if (widget.isAdmin) ...[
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
                        color: AppTheme.brandColor,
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
  final Color? borderColor;
  final IconData? icon;
  final Color? iconColor;

  const _LegendItem({
    required this.color,
    required this.label,
    this.borderColor,
    this.icon,
    this.iconColor,
  });
}

class _ViewToggleBtn extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ViewToggleBtn({required this.label, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isActive ? AppTheme.brandColor : const Color(0xCCFFFFFF),
          ),
        ),
      ),
    );
  }
}
