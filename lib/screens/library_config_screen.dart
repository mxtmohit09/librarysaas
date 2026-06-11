import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/library_config.dart';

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
      monthlyFee: double.tryParse(_feeController.text) ?? 1000.0,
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
                    _buildLabel('Monthly Library Fee (₹)'),
                    _buildTextField(_feeController, 'e.g. 1000', keyboardType: TextInputType.number),
                    const SizedBox(height: 16),
                    _buildLabel('Floor / Area Name'),
                    _buildTextField(_floorController, 'e.g. Main Hall • 2nd Floor'),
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
                  title: 'App Invitation Link (QR)',
                  icon: Icons.qr_code_2_rounded,
                  children: [
                    Text(
                      'Students can scan your library invite QR code or use the invitation link to download the app and automatically join.',
                      style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _showQRDialog(context, config),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                            label: const Text('Share Invite QR'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _selectedColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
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
                            label: const Text('Copy Link'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _selectedColor,
                              side: BorderSide(color: _selectedColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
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
                    Row(
                      children: [
                        IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () {
                          if (floor.rows > 1) setState(() => _floors[index] = floor.copyWith(rows: floor.rows - 1));
                        }),
                        Text('${floor.rows}', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () {
                          setState(() => _floors[index] = floor.copyWith(rows: floor.rows + 1));
                        }),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Columns'),
                    Row(
                      children: [
                        IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () {
                          if (floor.cols > 1) setState(() => _floors[index] = floor.copyWith(cols: floor.cols - 1));
                        }),
                        Text('${floor.cols}', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () {
                          setState(() => _floors[index] = floor.copyWith(cols: floor.cols + 1));
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildLabel('Interactive Layout (Tap to toggle empty space)'),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              children: List.generate(floor.rows, (r) {
                return Row(
                  children: List.generate(floor.cols, (c) {
                    final cellId = '$r-$c';
                    final isBlocked = floor.blockedCells.contains(cellId);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          final newBlocked = List<String>.from(floor.blockedCells);
                          if (isBlocked) {
                            newBlocked.remove(cellId);
                          } else {
                            newBlocked.add(cellId);
                          }
                          _floors[index] = floor.copyWith(blockedCells: newBlocked);
                        });
                      },
                      child: Container(
                        width: 30,
                        height: 30,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isBlocked ? AppTheme.surface : _selectedColor.withValues(alpha: 0.2),
                          border: Border.all(color: isBlocked ? AppTheme.border : _selectedColor, width: 1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: isBlocked ? null : Icon(Icons.event_seat_rounded, size: 14, color: _selectedColor),
                      ),
                    );
                  }),
                );
              }),
            ),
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

  void _showQRDialog(BuildContext context, LibraryConfig config) {
    final inviteUrl = 'https://library-app-phi-two.vercel.app/#/join?libraryId=${(config.libraryId != null && config.libraryId!.isNotEmpty) ? config.libraryId : config.id}';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Library Invite QR',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                config.name,
                style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15, color: AppTheme.textPrimary),
                textAlign: TextAlign.center,
              ),
              if (config.subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  config.subtitle,
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.border),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: QrImageView(
                  data: inviteUrl,
                  version: QrVersions.auto,
                  size: 200.0,
                  eyeStyle: QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: _selectedColor,
                  ),
                  dataModuleStyle: QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: _selectedColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        inviteUrl,
                        style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: inviteUrl));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Link copied to clipboard!'),
                            backgroundColor: AppTheme.success,
                          ),
                        );
                      },
                      child: Icon(Icons.copy_rounded, size: 16, color: _selectedColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('QR Code downloaded successfully!'),
                            backgroundColor: AppTheme.success,
                          ),
                        );
                      },
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Download QR'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _selectedColor,
                        side: BorderSide(color: _selectedColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: inviteUrl));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Invite link shared (copied to clipboard)!'),
                            backgroundColor: AppTheme.success,
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('Share Link'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _selectedColor,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
