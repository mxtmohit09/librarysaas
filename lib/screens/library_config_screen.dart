import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/library_config.dart';
import '../models/subscription_plan.dart';

class LibraryConfigScreen extends ConsumerStatefulWidget {
  const LibraryConfigScreen({super.key});

  @override
  ConsumerState<LibraryConfigScreen> createState() => _LibraryConfigScreenState();
}

class _LibraryConfigScreenState extends ConsumerState<LibraryConfigScreen> {
  final _nameController = TextEditingController();
  final _capacityController = TextEditingController();
  final _hoursController = TextEditingController();
  final _floorController = TextEditingController();
  final _feeController = TextEditingController();
  final _cabinFeeController = TextEditingController();
  final _lockerFeeController = TextEditingController();
  
  Color _selectedColor = AppTheme.brandColor;
  List<FloorPlan> _floors = [];
  bool _isInit = false;

  final List<Color> _brandColors = const [
    Color(0xFFF97316), // Orange
    Color(0xFF3B82F6), // Blue
    Color(0xFF8B5CF6), // Purple
    Color(0xFF10B981), // Emerald
    Color(0xFFE11D48), // Rose
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      final config = ref.read(libraryConfigProvider);
      _nameController.text = config.name;
      _capacityController.text = config.totalCapacity.toString();
      _hoursController.text = config.openingHours;
      _floorController.text = config.floor;
      _feeController.text = config.monthlyFee.toStringAsFixed(0);
      _cabinFeeController.text = config.monthlyFeeCabin.toStringAsFixed(0);
      _lockerFeeController.text = config.monthlyFeeLocker.toStringAsFixed(0);
      _selectedColor = config.brandColor;
      _floors = List.from(config.floors);
      _isInit = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _capacityController.dispose();
    _hoursController.dispose();
    _floorController.dispose();
    _feeController.dispose();
    _cabinFeeController.dispose();
    _lockerFeeController.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    final currentConfig = ref.read(libraryConfigProvider);
    final newConfig = LibraryConfig(
      id: currentConfig.id,
      name: _nameController.text.trim(),
      totalCapacity: int.tryParse(_capacityController.text) ?? 50,
      openingHours: _hoursController.text.trim(),
      floor: _floorController.text.trim(),
      monthlyFee: double.tryParse(_feeController.text) ?? currentConfig.monthlyFee,
      monthlyFeeCabin: double.tryParse(_cabinFeeController.text) ?? currentConfig.monthlyFeeCabin,
      monthlyFeeLocker: double.tryParse(_lockerFeeController.text) ?? currentConfig.monthlyFeeLocker,
      brandColor: _selectedColor,
      floors: _floors,
      libraryId: currentConfig.libraryId,
    );
    try {
      await ref.read(libraryConfigProvider.notifier).updateConfig(newConfig);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Library configuration saved successfully!'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save configuration: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
        final config = ref.watch(libraryConfigProvider);
    final plansAsync = ref.watch(subscriptionPlansStreamProvider);
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildSectionCard(
                  title: 'Library Identity',
                  icon: Icons.domain_rounded,
                  children: [
                    _buildLabel('Library Name'),
                    _buildTextField(_nameController, 'e.g. Central Knowledge Hub'),
                    const SizedBox(height: 16),
                    _buildLabel('Brand Color'),
                    const SizedBox(height: 8),
                    _buildColorPicker(),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Operating Info',
                  icon: Icons.access_time_rounded,
                  children: [
                    _buildLabel('Operating Hours'),
                    _buildTextField(_hoursController, 'e.g. 08:00 AM - 10:00 PM'),
                    const SizedBox(height: 16),
                    _buildLabel('Total Seat Capacity'),
                    _buildTextField(_capacityController, 'e.g. 150', keyboardType: TextInputType.number),
                    const SizedBox(height: 16),

                    _buildLabel('Floor / Area Name'),
                    _buildTextField(_floorController, 'e.g. Main Hall • 2nd Floor'),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Seat Base Pricing',
                  icon: Icons.currency_rupee_rounded,
                  children: [
                    _buildLabel('Normal Seat Price (₹ / Month)'),
                    _buildTextField(_feeController, 'e.g. 1000', keyboardType: TextInputType.number),
                    const SizedBox(height: 16),
                    _buildLabel('Cabin Seat Price (₹ / Month)'),
                    _buildTextField(_cabinFeeController, 'e.g. 1500', keyboardType: TextInputType.number),
                    const SizedBox(height: 16),
                    _buildLabel('Locker Seat Price (₹ / Month)'),
                    _buildTextField(_lockerFeeController, 'e.g. 1200', keyboardType: TextInputType.number),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Floor Plans & Layouts',
                  icon: Icons.map_rounded,
                  children: [
                    ..._floors.asMap().entries.map((entry) => _buildFloorEditor(entry.key, entry.value)),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _floors.add(FloorPlan(
                              id: 'floor_${_floors.length + 1}',
                              floorName: 'New Floor',
                              rows: 8,
                              cols: 10,
                            ));
                          });
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Floor'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _selectedColor,
                          side: BorderSide(color: _selectedColor),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Subscription Plans',
                  icon: Icons.payments_outlined,
                  children: [
                    plansAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
                      error: (err, _) => Text('Error loading plans: $err'),
                      data: (plans) {
                        if (plans.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No subscription plans added yet.',
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontStyle: FontStyle.italic),
                            ),
                          );
                        }
                        return Column(
                          children: plans.map((plan) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceVariant,
                                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                                border: Border.all(color: AppTheme.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(plan.name, style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.textPrimary)),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            if (plan.discount > 0) ...[
                                              Text(
                                                '₹${plan.price.toStringAsFixed(0)}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
                                                  color: AppTheme.textTertiary,
                                                  decoration: TextDecoration.lineThrough,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '₹${plan.effectivePrice.toStringAsFixed(0)}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
                                                  color: AppTheme.success,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.successLight,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '₹${plan.discount.toStringAsFixed(0)} OFF',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 9,
                                                    color: AppTheme.success,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ] else ...[
                                              Text(
                                                '₹${plan.price.toStringAsFixed(0)}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                            Text(
                                              ' · ${plan.durationDays} Days',
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error, size: 20),
                                    onPressed: () => _deletePlan(plan),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _showAddPlanDialog(context, config),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Create Subscription Plan'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _selectedColor,
                          side: BorderSide(color: _selectedColor),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'App Invitation & Library Code',
                  icon: Icons.share_rounded,
                  children: [
                    Text(
                      'Students can register manually using your Library ID/Code or use the invitation link to join automatically.',
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    _buildLabel('Library ID / Code'),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            config.libraryId ?? config.id,
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.brandColor, letterSpacing: 0.5),
                          ),
                          IconButton(
                            icon: Icon(Icons.copy_rounded, color: _selectedColor, size: 20),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: config.libraryId ?? config.id));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Library ID copied to clipboard!'),
                                  backgroundColor: AppTheme.success,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final inviteUrl = 'https://library-app-phi-two.vercel.app/#/join?libraryId=${(config.libraryId != null && config.libraryId!.isNotEmpty) ? config.libraryId : config.id}';
                          Clipboard.setData(ClipboardData(text: inviteUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Invitation link copied to clipboard!'),
                              backgroundColor: AppTheme.success,
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy Invitation Link'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _selectedColor,
                          side: BorderSide(color: _selectedColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Account Settings',
                  icon: Icons.person_rounded,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmLogout(context),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Log Out from Admin'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.error,
                          side: const BorderSide(color: AppTheme.error),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 80),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 48, 20, 20),
      color: AppTheme.surface,
      child: Row(
        children: [
          if (Navigator.canPop(context)) ...[
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.pop(context),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Configuration',
                    style: GoogleFonts.inter(
                        fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, letterSpacing: -0.3)),
                const SizedBox(height: 2),
                Text('Global settings and branding',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _saveConfig,
            style: ElevatedButton.styleFrom(
              backgroundColor: _selectedColor,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text('Save', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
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
            children: [
              Icon(icon, size: 20, color: _selectedColor),
              const SizedBox(width: 8),
              Text(title,
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, {TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppTheme.surfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          borderSide: BorderSide(color: _selectedColor, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildFloorEditor(int index, FloorPlan floor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.border),
      ),
      child: ExpansionTile(
        title: Text(floor.floorName, style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14)),
        childrenPadding: const EdgeInsets.all(16),
        children: [
          _buildLabel('Floor Name'),
          TextFormField(
            initialValue: floor.floorName,
            onChanged: (val) {
              _floors[index] = floor.copyWith(floorName: val);
            },
            decoration: InputDecoration(
              filled: true,
              fillColor: AppTheme.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Rows'),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        border: Border.all(color: AppTheme.border),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.remove_rounded, size: 20, color: AppTheme.textSecondary),
                            onPressed: () {
                              if (floor.rows > 1) {
                                setState(() => _floors[index] = floor.copyWith(rows: floor.rows - 1));
                              }
                            },
                          ),
                          Container(
                            alignment: Alignment.center,
                            width: 32,
                            child: Text(
                              '${floor.rows}',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.add_rounded, size: 20, color: AppTheme.textSecondary),
                            onPressed: () {
                              setState(() => _floors[index] = floor.copyWith(rows: floor.rows + 1));
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Columns'),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        border: Border.all(color: AppTheme.border),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.remove_rounded, size: 20, color: AppTheme.textSecondary),
                            onPressed: () {
                              if (floor.cols > 1) {
                                setState(() => _floors[index] = floor.copyWith(cols: floor.cols - 1));
                              }
                            },
                          ),
                          Container(
                            alignment: Alignment.center,
                            width: 32,
                            child: Text(
                              '${floor.cols}',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.add_rounded, size: 20, color: AppTheme.textSecondary),
                            onPressed: () {
                              setState(() => _floors[index] = floor.copyWith(cols: floor.cols + 1));
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildLabel('Interactive Layout (Tap cell to change seat type)'),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              children: List.generate(floor.rows, (r) {
                return Row(
                  children: List.generate(floor.cols, (c) {
                    final cellId = '$r-$c';
                    final isBlocked = floor.blockedCells.contains(cellId);
                    final isCabin = floor.cabinCells.contains(cellId);
                    final isLocker = floor.lockerCells.contains(cellId);

                    Color cellColor;
                    Color borderColor;
                    IconData? cellIcon;
                    Color iconColor;

                    if (isBlocked) {
                      cellColor = Colors.transparent;
                      borderColor = AppTheme.border.withValues(alpha: 0.3);
                      cellIcon = null;
                      iconColor = Colors.transparent;
                    } else if (isCabin) {
                      cellColor = Colors.white;
                      borderColor = const Color(0xFFF97316);
                      cellIcon = Icons.table_restaurant_rounded;
                      iconColor = const Color(0xFFF97316);
                    } else if (isLocker) {
                      cellColor = Colors.white;
                      borderColor = const Color(0xFF3B82F6);
                      cellIcon = Icons.lock_rounded;
                      iconColor = const Color(0xFF3B82F6);
                    } else {
                      cellColor = Colors.white;
                      borderColor = _selectedColor;
                      cellIcon = Icons.event_seat_rounded;
                      iconColor = _selectedColor;
                    }

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          final newBlocked = List<String>.from(floor.blockedCells);
                          final newCabin = List<String>.from(floor.cabinCells);
                          final newLocker = List<String>.from(floor.lockerCells);

                          if (!isBlocked && !isCabin && !isLocker) {
                            // Normal -> Cabin
                            newCabin.add(cellId);
                          } else if (isCabin) {
                            // Cabin -> Locker
                            newCabin.remove(cellId);
                            newLocker.add(cellId);
                          } else if (isLocker) {
                            // Locker -> Blocked
                            newLocker.remove(cellId);
                            newBlocked.add(cellId);
                          } else if (isBlocked) {
                            // Blocked -> Normal
                            newBlocked.remove(cellId);
                          }

                          _floors[index] = floor.copyWith(
                            blockedCells: newBlocked,
                            cabinCells: newCabin,
                            lockerCells: newLocker,
                          );
                        });
                      },
                      child: Container(
                        width: 30,
                        height: 30,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: cellColor,
                          border: Border.all(color: borderColor, width: 1.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: cellIcon != null 
                            ? Icon(cellIcon, size: 14, color: iconColor)
                            : null,
                      ),
                    );
                  }),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(_selectedColor, Icons.event_seat_rounded, 'Normal'),
              const SizedBox(width: 16),
              _buildLegendItem(const Color(0xFFF97316), Icons.table_restaurant_rounded, 'Cabin'),
              const SizedBox(width: 16),
              _buildLegendItem(const Color(0xFF3B82F6), Icons.lock_rounded, 'Locker'),
              const SizedBox(width: 16),
              _buildLegendItem(AppTheme.border, null, 'Blocked'),
            ],
          ),
          if (_floors.length > 1) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _floors.removeAt(index);
                  });
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove Floor'),
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildColorPicker() {
    return Wrap(
      spacing: 12,
      children: _brandColors.map((color) {
        final isSelected = _selectedColor == color;
        return GestureDetector(
          onTap: () => setState(() => _selectedColor = color),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: isSelected ? Border.all(color: AppTheme.textPrimary, width: 2) : null,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: isSelected ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
          ),
        );
      }).toList(),
    );
  }

  void _showAddPlanDialog(BuildContext context, LibraryConfig config) {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    final durationController = TextEditingController(text: '30');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('New Subscription Plan', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLabel('Plan Name'),
            _buildTextField(nameController, 'e.g. Monthly Premium'),
            const SizedBox(height: 12),
            _buildLabel('Price (₹)'),
            _buildTextField(priceController, 'e.g. 1200', keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            _buildLabel('Duration (Days)'),
            _buildTextField(durationController, 'e.g. 30', keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _selectedColor, foregroundColor: Colors.white),
            onPressed: () async {
              final name = nameController.text.trim();
              final price = double.tryParse(priceController.text) ?? 0.0;
              final discount = 0.0;
              final duration = int.tryParse(durationController.text) ?? 30;

              if (name.isEmpty || price <= 0) return;

              try {
                final repo = ref.read(libraryRepositoryProvider);
                await repo.saveSubscriptionPlan(SubscriptionPlan(
                  id: '',
                  libraryId: config.libraryId ?? config.id,
                  name: name,
                  price: price,
                  durationDays: duration,
                  discount: discount,
                ));
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error saving plan: $e'),
                      backgroundColor: AppTheme.error,
                    ),
                  );
                }
              }
            },
            child: const Text('Save Plan'),
          ),
        ],
      ),
    );
  }

  void _deletePlan(SubscriptionPlan plan) async {
    try {
      final repo = ref.read(libraryRepositoryProvider);
      await repo.deleteSubscriptionPlan(plan.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting plan: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Widget _buildLegendItem(Color color, IconData? icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: icon == null ? Colors.transparent : Colors.white,
            border: Border.all(
              color: icon == null ? AppTheme.border.withValues(alpha: 0.5) : color,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: icon != null 
              ? Icon(icon, size: 10, color: color) 
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  void _confirmLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        title: Text('Log Out',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        content: Text('Are you sure you want to log out?',
            style: GoogleFonts.inter(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Log Out',
                style: GoogleFonts.inter(color: AppTheme.error, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      if (context.mounted) Navigator.pop(context); // Close settings screen
      ref.read(authProvider.notifier).logout();
    }
  }
}
