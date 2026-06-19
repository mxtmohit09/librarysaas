import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/seat.dart';
import '../models/library_config.dart';

class SeatSelectionScreen extends ConsumerStatefulWidget {
  const SeatSelectionScreen({super.key});

  @override
  ConsumerState<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends ConsumerState<SeatSelectionScreen> {
  String? _selectedFloorId;
  String _selectedTypeFilter = 'all'; // 'all', 'normal', 'cabin', 'locker'

  @override
  Widget build(BuildContext context) {
    final LibraryConfig config = ref.watch(libraryConfigStreamProvider).value ?? ref.watch(libraryConfigProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);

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
                child: _buildHeader(config, activeFloorId),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // ── Filters & Legend ──
                    _buildFilters(),
                    const SizedBox(height: 12),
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
                            _buildColumnHeaders(activeFloor),
                            const SizedBox(height: 8),
                            ...List.generate(activeFloor.rows, (r) {
                              final rowLabel = r < 26 ? String.fromCharCode(65 + r) : 'R${r + 1}';
                              return _buildSeatRow(rowLabel, r, activeFloor, seats);
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 48),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(LibraryConfig config, String activeFloorId) {
    final floors = config.floors;
    return Container(
      decoration: const BoxDecoration(color: AppTheme.brandDark),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select a Seat',
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      'Pick an empty seat to assign to the student',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (floors.length > 1) ...[
            const SizedBox(height: 14),
            SizedBox(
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
                          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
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
          ],
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildFilterChip('All Seats', 'all', Icons.grid_view_rounded),
          const SizedBox(width: 8),
          _buildFilterChip('Normal', 'normal', Icons.event_seat_rounded),
          const SizedBox(width: 8),
          _buildFilterChip('Cabin', 'cabin', Icons.table_restaurant_rounded),
          const SizedBox(width: 8),
          _buildFilterChip('Locker', 'locker', Icons.lock_rounded),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, IconData icon) {
    final isSelected = _selectedTypeFilter == value;
    final activeColor = value == 'normal'
        ? AppTheme.brandColor
        : (value == 'cabin' ? AppTheme.accent : (value == 'locker' ? AppTheme.warning : AppTheme.brandColor));

    return GestureDetector(
      onTap: () => setState(() => _selectedTypeFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          border: Border.all(color: isSelected ? activeColor : AppTheme.border),
          boxShadow: isSelected ? AppTheme.softShadow : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegend() {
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
        children: const [
          _LegendItem(
            color: AppTheme.brandLight,
            borderColor: AppTheme.brandColor,
            label: 'Available (Normal)',
            icon: Icons.event_seat_rounded,
            iconColor: AppTheme.brandColor,
          ),
          _LegendItem(
            color: AppTheme.accentLight,
            borderColor: AppTheme.accent,
            label: 'Available (Cabin)',
            icon: Icons.table_restaurant_rounded,
            iconColor: AppTheme.accent,
          ),
          _LegendItem(
            color: AppTheme.warningLight,
            borderColor: AppTheme.warning,
            label: 'Available (Locker)',
            icon: Icons.lock_rounded,
            iconColor: AppTheme.warning,
          ),
          _LegendItem(
            color: AppTheme.surfaceVariant,
            borderColor: AppTheme.border,
            label: 'Unavailable',
            icon: Icons.event_seat_rounded,
            iconColor: AppTheme.textTertiary,
          ),
        ],
      ),
    );
  }

  Widget _buildColumnHeaders(FloorPlan floor) {
    return Row(
      children: [
        const SizedBox(width: 32),
        ...List.generate(floor.cols, (c) => Container(
              width: 52,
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

            final matchesFilter = _selectedTypeFilter == 'all' || seat.seatType == _selectedTypeFilter;

            return Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: _SeatSelectionWidget(
                seat: seat,
                matchesFilter: matchesFilter,
                onTap: () {
                  if (isBlocked) return;
                  if (seat.isAssigned) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('This seat is not available.'),
                      backgroundColor: AppTheme.error,
                      behavior: SnackBarBehavior.floating,
                    ));
                  } else {
                    Navigator.pop(context, seat);
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SeatSelectionWidget extends StatelessWidget {
  final Seat seat;
  final bool matchesFilter;
  final VoidCallback onTap;

  const _SeatSelectionWidget({
    required this.seat,
    required this.matchesFilter,
    required this.onTap,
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
    final String typeLabel;
    final IconData iconData = isCabin
        ? Icons.table_restaurant_rounded
        : (isLocker ? Icons.lock_rounded : Icons.event_seat_rounded);

    final double opacity = matchesFilter ? 1.0 : 0.25;

    if (seat.isAssigned) {
      // Unavailable
      bgColor = AppTheme.surfaceVariant;
      borderColor = AppTheme.border;
      textColor = AppTheme.textTertiary;
      iconColor = AppTheme.textTertiary;
      typeLabel = seat.seatType.toUpperCase();
    } else {
      // Available
      if (isCabin) {
        bgColor = AppTheme.accentLight;
        borderColor = AppTheme.accent;
        textColor = AppTheme.accent;
        iconColor = AppTheme.accent;
        typeLabel = 'CABIN';
      } else if (isLocker) {
        bgColor = AppTheme.warningLight;
        borderColor = AppTheme.warning;
        textColor = AppTheme.warningDark;
        iconColor = AppTheme.warning;
        typeLabel = 'LOCKER';
      } else {
        bgColor = AppTheme.brandLight;
        borderColor = AppTheme.brandColor;
        textColor = AppTheme.brandDark;
        iconColor = AppTheme.brandColor;
        typeLabel = 'NORMAL';
      }
    }

    return GestureDetector(
      onTap: seat.isAssigned ? null : onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: opacity,
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: seat.isAssigned ? 1 : 1.8,
            ),
            boxShadow: seat.isAssigned
                ? []
                : [
                    BoxShadow(
                      color: borderColor.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                iconData,
                color: iconColor,
                size: 14,
              ),
              const SizedBox(height: 1),
              Text(
                seat.seatLabel,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                typeLabel,
                style: GoogleFonts.inter(
                  fontSize: 6.5,
                  fontWeight: FontWeight.w700,
                  color: seat.isAssigned ? AppTheme.textTertiary : textColor.withValues(alpha: 0.7),
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;
  final IconData icon;
  final Color iconColor;

  const _LegendItem({
    required this.color,
    required this.borderColor,
    required this.label,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: Center(
            child: Icon(
              icon,
              size: 10,
              color: iconColor,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
