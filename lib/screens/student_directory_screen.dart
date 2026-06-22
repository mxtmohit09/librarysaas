import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/subscription_plan.dart';
import 'seat_selection_screen.dart';
import 'student_profile_detail_screen.dart';

class StudentDirectoryScreen extends ConsumerStatefulWidget {
  const StudentDirectoryScreen({super.key});

  @override
  ConsumerState<StudentDirectoryScreen> createState() => _StudentDirectoryScreenState();
}

class _StudentDirectoryScreenState extends ConsumerState<StudentDirectoryScreen> {
  String _search = '';
  String _filter = 'all'; // 'all', 'paid', 'due'
  String? _selectedPlanId;

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersStreamProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);
    final seats = seatsAsync.value ?? [];
    final adminUser = ref.watch(authProvider);
    final plansAsync = ref.watch(subscriptionPlansStreamProvider);
    final plans = plansAsync.value ?? [];

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (users) {
          final activeApproved = users.where((u) => u.role == 'student' && !u.isInactive && u.isApproved).toList();
          final pendingStudents = users.where((u) => u.role == 'student' && !u.isInactive && !u.isApproved).toList();
          final inactiveStudents = users.where((u) => u.role == 'student' && u.isInactive).toList();
          
          final sourceList = _filter == 'all' 
              ? activeApproved 
              : (_filter == 'pending' ? pendingStudents : inactiveStudents);

          final filtered = sourceList.where((u) {
            if (_selectedPlanId != null && u.subscriptionPlanId != _selectedPlanId) return false;
            final matchSearch = _search.isEmpty ||
                u.name.toLowerCase().contains(_search.toLowerCase()) ||
                u.phone.contains(_search) ||
                (u.studentId != null && u.studentId!.toLowerCase().contains(_search.toLowerCase())) ||
                u.email.toLowerCase().contains(_search.toLowerCase());
            return matchSearch;
          }).toList();

          final activeCount = activeApproved.where((u) => _selectedPlanId == null || u.subscriptionPlanId == _selectedPlanId).length;
          final pendingCount = pendingStudents.where((u) => _selectedPlanId == null || u.subscriptionPlanId == _selectedPlanId).length;
          final inactiveCount = inactiveStudents.where((u) => _selectedPlanId == null || u.subscriptionPlanId == _selectedPlanId).length;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeader(context, adminUser?.libraryId ?? 'N/A'),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Search bar
                    TextField(
                      onChanged: (v) => setState(() => _search = v),
                      style: GoogleFonts.inter(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search by name, ID, phone, or email…',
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
                    // Plan Filter Chips
                    if (plans.isNotEmpty) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: const Text('All Plans'),
                              selected: _selectedPlanId == null,
                              onSelected: (selected) {
                                if (selected) setState(() => _selectedPlanId = null);
                              },
                              showCheckmark: false,
                              labelStyle: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _selectedPlanId == null ? Colors.white : AppTheme.textSecondary,
                              ),
                              backgroundColor: AppTheme.surface,
                              selectedColor: AppTheme.brandColor,
                              side: BorderSide(color: _selectedPlanId == null ? AppTheme.brandColor : AppTheme.border),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                            ),
                            ...plans.map((plan) {
                              final isSelected = _selectedPlanId == plan.id;
                              return Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: ChoiceChip(
                                  label: Text(plan.name),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    setState(() {
                                      if (selected) {
                                        _selectedPlanId = plan.id;
                                      } else {
                                        _selectedPlanId = null;
                                      }
                                    });
                                  },
                                  showCheckmark: false,
                                  labelStyle: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected ? Colors.white : AppTheme.textSecondary,
                                  ),
                                  backgroundColor: AppTheme.surface,
                                  selectedColor: AppTheme.brandColor,
                                  side: BorderSide(color: isSelected ? AppTheme.brandColor : AppTheme.border),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    // Filter chips
                    Row(
                      children: [
                        _FilterChip(label: 'Active ($activeCount)', value: 'all', current: _filter, onTap: (v) => setState(() => _filter = v)),
                        const SizedBox(width: 8),
                        if (pendingCount > 0) ...[
                          _FilterChip(label: 'Pending ($pendingCount)', value: 'pending', current: _filter, onTap: (v) => setState(() => _filter = v), color: AppTheme.warning),
                          const SizedBox(width: 8),
                        ],
                        if (inactiveCount > 0) ...[
                          _FilterChip(label: 'Inactive ($inactiveCount)', value: 'inactive', current: _filter, onTap: (v) => setState(() => _filter = v), color: Colors.grey),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Student cards
                    if (filtered.isEmpty)
                      _EmptyState()
                    else
                      ...filtered.map((student) {
                        final assignedSeat = seats.cast<dynamic>().firstWhere(
                          (s) => s.assignedStudentId == student.id,
                          orElse: () => null,
                        );
                        final seatLabel = assignedSeat?.seatLabel;
                        return _StudentCard(
                          student: student,
                          seatLabel: seatLabel,
                          isAdmin: adminUser?.role == 'admin',
                        );
                      }),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String libId) {
    return Container(
      decoration: const BoxDecoration(color: AppTheme.brandDark),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Stack(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Students',
                      style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _showAddStudentDialog(context, libId),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFFFFF),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.person_add_rounded, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text('Add', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showStudentAddedDialog(BuildContext context, String studentName, String email, String password) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
        backgroundColor: AppTheme.surface,
        icon: const Icon(
          Icons.check_circle_outline_rounded,
          color: AppTheme.success,
          size: 48,
        ),
        title: Text(
          'Student Added Successfully',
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
                '$studentName has been added to your library directory.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Login Credentials:', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.textPrimary)),
                    const SizedBox(height: 8),
                    SelectableText('Email: $email', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                    SelectableText('Password: $password', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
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

  void _showAddStudentDialog(BuildContext context, String libId) async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _AddStudentBottomSheet(libId: libId),
      ),
    );

    if (result != null && mounted) {
      _showStudentAddedDialog(this.context, result['name']!, result['email']!, result['password']!);
    }
  }
}

class _AddStudentBottomSheet extends ConsumerStatefulWidget {
  final String libId;
  const _AddStudentBottomSheet({required this.libId});

  @override
  ConsumerState<_AddStudentBottomSheet> createState() => _AddStudentBottomSheetState();
}

class _AddStudentBottomSheetState extends ConsumerState<_AddStudentBottomSheet> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  bool _isLoading = false;

  SubscriptionPlan? _selectedPlan;
  bool _isPlanInit = false;
  Seat? _selectedSeat;
  DateTime? _selectedDob;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();
    if (name.isEmpty || phone.isEmpty || _selectedDob == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in Name, Phone number, and Date of Birth.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      final config = ref.read(libraryConfigProvider);
      
      double? feeAmountPaid;
      if (_selectedPlan != null && _selectedSeat != null) {
        final seatType = _selectedSeat!.seatType;
        final basePrice = seatType == 'cabin' ? config.monthlyFeeCabin : (seatType == 'locker' ? config.monthlyFeeLocker : config.monthlyFee);
        final durationMonths = _selectedPlan!.durationDays / 30.0;
        final totalBasePrice = basePrice * durationMonths;
        feeAmountPaid = totalBasePrice - _selectedPlan!.discount;
      }

      final result = await repo.addOfflineStudent(
        name: name,
        phone: phone,
        adminLibraryId: widget.libId,
        dob: _selectedDob!,
        libraryName: config.name,
        address: address.isEmpty ? null : address,
        subscriptionPlanId: _selectedPlan?.id,
        subscriptionPlanName: _selectedPlan?.name,
        seatId: _selectedSeat?.id,
        feeAmountPaid: feeAmountPaid,
      );
      if (mounted) {
        Navigator.pop(context, {
          'name': name,
          'email': result['email'] ?? '',
          'password': result['password'] ?? '',
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add student: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(subscriptionPlansStreamProvider);
    final plans = plansAsync.value ?? [];
    final config = ref.watch(libraryConfigProvider);

    if (!_isPlanInit && plans.isNotEmpty) {
      _selectedPlan = plans.first;
      _isPlanInit = true;
    }

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppTheme.radiusXl),
          topRight: Radius.circular(AppTheme.radiusXl),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Add Student', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                  Text('Register a student manually', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: AppTheme.textSecondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          Text('Full Name', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              hintText: 'John Doe',
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),

          Text('Date of Birth', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
                firstDate: DateTime(1950),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setState(() => _selectedDob = picked);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                color: AppTheme.surface,
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cake_rounded, color: AppTheme.brandColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedDob != null ? DateFormat('dd MMM yyyy').format(_selectedDob!) : 'Select Date of Birth',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: _selectedDob != null ? FontWeight.w600 : FontWeight.normal),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          Text('Phone Number', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: '+91 9876543210',
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          
          Text('Address (Optional)', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          TextField(
            controller: _addressController,
            decoration: InputDecoration(
              hintText: '123 Main St, City',
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),

          Text('Assign Seat (Optional)', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final Seat? seat = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SeatSelectionScreen()),
              );
              if (seat != null) {
                setState(() => _selectedSeat = seat);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                color: AppTheme.surface,
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_seat_rounded, color: AppTheme.brandColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedSeat != null ? 'Seat ${_selectedSeat!.seatLabel} (${_selectedSeat!.seatType.toUpperCase()})' : 'Tap to pick seat from map',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: _selectedSeat != null ? FontWeight.w600 : FontWeight.normal),
                    ),
                  ),
                  const Icon(Icons.map_rounded, color: AppTheme.brandColor, size: 20),
                ],
              ),
            ),
          ),
          if (_selectedSeat == null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monthly Base Pricing', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _PricePill(icon: Icons.event_seat_rounded, label: 'Normal', price: config.monthlyFee),
                      _PricePill(icon: Icons.table_restaurant_rounded, label: 'Cabin', price: config.monthlyFeeCabin),
                      _PricePill(icon: Icons.lock_rounded, label: 'Locker', price: config.monthlyFeeLocker),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _selectedSeat = null;
                  _selectedPlan = null;
                  _isPlanInit = false;
                }),
                child: Text('Clear Selection', style: GoogleFonts.inter(color: AppTheme.error, fontSize: 12)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Subscription Plan', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
            const SizedBox(height: 8),
            plansAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error loading plans: $e'),
              data: (planList) {
                if (planList.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text('No plans configured. Go to Configuration to add plans.', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textTertiary, fontStyle: FontStyle.italic)),
                  );
                }
                return DropdownButtonFormField<SubscriptionPlan>(
                  initialValue: _selectedPlan,
                  items: planList.map((plan) {
                    final basePrice = (() {
                      final seatType = _selectedSeat!.seatType;
                      return seatType == 'cabin' ? config.monthlyFeeCabin : (seatType == 'locker' ? config.monthlyFeeLocker : config.monthlyFee);
                    })();
                    final durationMonths = plan.durationDays / 30.0;
                    final totalBasePrice = basePrice * durationMonths;
                    final finalPrice = totalBasePrice - plan.discount;
                    
                    return DropdownMenuItem<SubscriptionPlan>(
                      value: plan,
                      child: Text('${plan.name} (₹${finalPrice.toStringAsFixed(0)} for ${plan.durationDays} Days)', style: GoogleFonts.inter(fontSize: 14)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => _selectedPlan = val);
                  },
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppTheme.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: BorderSide.none),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 32),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
              ),
              child: _isLoading 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save Student', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
      ),
    );
  }
}

class _PricePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final double price;

  const _PricePill({required this.icon, required this.label, required this.price});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppTheme.brandColor, size: 18),
        const SizedBox(height: 4),
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.w500)),
        Text('₹${price.toStringAsFixed(0)}', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w700)),
      ],
    );
  }
}


class _StudentCard extends ConsumerWidget {
  final UserProfile student;
  final String? seatLabel;
  final bool isAdmin;

  const _StudentCard({required this.student, this.seatLabel, required this.isAdmin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initials = student.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
    final isInactive = student.isInactive;
    final isPaid = student.feesStatus == 'paid' && !isInactive;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudentProfileDetailScreen(student: student),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.cardShadow,
          border: Border.all(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Top colored stripe for pending
            if (isInactive)
              Container(
                height: 3,
                color: Colors.grey,
              )
            else if (isAdmin && !student.isApproved)
              Container(
                height: 3,
                color: AppTheme.warning,
              )
            else if (student.feesStatus == 'due' && student.isApproved)
              Container(
                height: 3,
                color: AppTheme.error,
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Premium Avatar
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isInactive ? Colors.grey : (isPaid ? AppTheme.brandColor : (
                        student.isApproved ? AppTheme.error : AppTheme.warning
                      )),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.brandColor.withValues(alpha: 0.2),
                          blurRadius: 8, offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        initials.toUpperCase(),
                        style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                student.name,
                                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!student.isApproved)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.warning,
                                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                                ),
                                child: Text('PENDING', style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5)),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isInactive ? Colors.grey : (isPaid ? AppTheme.success : AppTheme.error),
                                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                                ),
                                child: Text(
                                  isInactive ? 'INACTIVE' : (isPaid ? 'PAID' : 'DUE'),
                                  style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (student.studentId != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.brandLight,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text('${student.studentId}', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.brandColor)),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(student.phone, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                            ),
                          ],
                        ),
                        if (seatLabel != null || student.subscriptionPlanName != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (seatLabel != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceVariant,
                                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.chair_alt_rounded, size: 10, color: AppTheme.textSecondary),
                                      const SizedBox(width: 3),
                                      Text('$seatLabel', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              if (student.subscriptionPlanName != null && student.subscriptionPlanName!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentLight,
                                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                                  ),
                                  child: Text('${student.subscriptionPlanName}', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.accent)),
                                ),
                            ],
                          ),
                        ],
                        if (student.membershipExpiryDate != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_rounded, size: 11,
                                color: student.membershipExpiryDate!.isBefore(DateTime.now()) ? AppTheme.error : AppTheme.textTertiary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Expires ${DateFormat('MMM d, yyyy').format(student.membershipExpiryDate!)}',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: student.membershipExpiryDate!.isBefore(DateTime.now()) ? AppTheme.error : AppTheme.textTertiary,
                                  fontWeight: student.membershipExpiryDate!.isBefore(DateTime.now()) ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (isAdmin && !student.isApproved) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _QuickActionButton(
                                icon: Icons.check_circle_outline_rounded, color: AppTheme.success,
                                label: 'Approve', onTap: () => _approveStudent(context, ref, student),
                              ),
                              _QuickActionButton(
                                icon: Icons.cancel_outlined, color: AppTheme.error,
                                label: 'Reject', onTap: () => _rejectStudent(context, ref, student),
                              ),
                            ],
                          ),
                        ] else if (isAdmin && (student.feesStatus == 'due' || (student.membershipExpiryDate?.isBefore(DateTime.now().add(const Duration(days: 7))) ?? false))) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _QuickActionButton(
                                icon: Icons.chat_rounded, color: const Color(0xFF25D366),
                                label: 'WhatsApp', onTap: () => _sendWhatsApp(context, student),
                              ),
                              _QuickActionButton(
                                icon: Icons.notifications_active_rounded, color: AppTheme.brandColor,
                                label: 'Notify', onTap: () => _sendAppNotification(context, ref, student),
                              ),
                              if (student.feesStatus == 'due')
                                _QuickActionButton(
                                  icon: Icons.payments_rounded, color: AppTheme.success,
                                  label: 'Mark Paid', onTap: () => _toggleFee(context, ref, student),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _approveStudent(BuildContext ctx, WidgetRef ref, UserProfile student) {
    final config = ref.read(libraryConfigProvider);
    final plansAsync = ref.read(subscriptionPlansStreamProvider);
    final plans = plansAsync.value ?? [];

    final TextEditingController feeController = TextEditingController(text: config.monthlyFee.toStringAsFixed(0));
    SubscriptionPlan? selectedPlan;
    Seat? selectedSeat;

    double getSeatPrice(Seat seat) {
      final seatType = seat.seatType;
      return seatType == 'cabin'
          ? config.monthlyFeeCabin
          : (seatType == 'locker' ? config.monthlyFeeLocker : config.monthlyFee);
    }

    double getCalculatedFee(Seat? seat, SubscriptionPlan? plan) {
      final base = seat != null ? getSeatPrice(seat) : config.monthlyFee;
      if (plan != null) {
        return plan.getDynamicPrice(base);
      }
      return base;
    }

    if (plans.isNotEmpty) {
      selectedPlan = plans.first;
      feeController.text = getCalculatedFee(selectedSeat, selectedPlan).toStringAsFixed(0);
    }

    showDialog(
      context: ctx,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text('Approve ${student.name}', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (plans.isNotEmpty) ...[
                  Text('Select Subscription Plan:', style: GoogleFonts.inter(fontSize: 14)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<SubscriptionPlan>(
                    initialValue: selectedPlan,
                    items: plans.map((plan) {
                      final dynamicPrice = getCalculatedFee(selectedSeat, plan);
                      return DropdownMenuItem<SubscriptionPlan>(
                        value: plan,
                        child: Text(plan.discount > 0 
                            ? '${plan.name} (₹${dynamicPrice.toStringAsFixed(0)} after ₹${plan.discount.toStringAsFixed(0)} off · ${plan.durationDays ~/ 30} Month${(plan.durationDays ~/ 30) > 1 ? 's' : ''})'
                            : '${plan.name} (₹${dynamicPrice.toStringAsFixed(0)} · ${plan.durationDays ~/ 30} Month${(plan.durationDays ~/ 30) > 1 ? 's' : ''})', style: GoogleFonts.inter(fontSize: 13)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          selectedPlan = val;
                          feeController.text = getCalculatedFee(selectedSeat, val).toStringAsFixed(0);
                        });
                      }
                    },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppTheme.surfaceVariant,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text('Enter initial fee amount to collect:', style: GoogleFonts.inter(fontSize: 14)),
                const SizedBox(height: 12),
                TextField(
                  controller: feeController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Assign Seat (Optional):', style: GoogleFonts.inter(fontSize: 14)),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final Seat? seat = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SeatSelectionScreen()),
                    );
                    if (seat != null) {
                      setState(() {
                        selectedSeat = seat;
                        feeController.text = getCalculatedFee(seat, selectedPlan).toStringAsFixed(0);
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.border),
                      borderRadius: BorderRadius.circular(8),
                      color: AppTheme.surfaceVariant,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_seat_rounded, color: AppTheme.brandColor, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selectedSeat != null ? 'Seat ${selectedSeat!.seatLabel}' : 'Tap to pick seat from map',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: selectedSeat != null ? FontWeight.w600 : FontWeight.normal),
                          ),
                        ),
                        const Icon(Icons.map_rounded, color: AppTheme.brandColor, size: 20),
                      ],
                    ),
                  ),
                ),
                if (selectedSeat != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.brandColor.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.brandColor.withValues(alpha: 0.15)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Seat Price (${selectedSeat!.seatType.toUpperCase()}):',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
                        ),
                        Text(
                          '₹${getSeatPrice(selectedSeat!).toStringAsFixed(0)}',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.brandColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        selectedSeat = null;
                        feeController.text = getCalculatedFee(null, selectedPlan).toStringAsFixed(0);
                      }),
                      child: Text('Clear Selection', style: GoogleFonts.inter(color: AppTheme.error, fontSize: 12)),
                    ),
                  )
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error, foregroundColor: Colors.white),
              onPressed: () async {
                final amt = double.tryParse(feeController.text) ?? 0;
                final repo = ref.read(libraryRepositoryProvider);
                await repo.approveStudent(
                  student.id,
                  feeAmount: amt,
                  markPaid: false,
                  seatId: selectedSeat?.id,
                  subscriptionPlanId: selectedPlan?.id,
                  subscriptionPlanName: selectedPlan?.name,
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Due'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success, foregroundColor: Colors.white),
              onPressed: () async {
                final amt = double.tryParse(feeController.text) ?? 0;
                final repo = ref.read(libraryRepositoryProvider);
                await repo.approveStudent(
                  student.id,
                  feeAmount: amt,
                  markPaid: true,
                  seatId: selectedSeat?.id,
                  subscriptionPlanId: selectedPlan?.id,
                  subscriptionPlanName: selectedPlan?.name,
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Deposit'),
            ),
          ],
        ),
      ),
    );
  }

  void _rejectStudent(BuildContext ctx, WidgetRef ref, UserProfile student) {
    showDialog(
      context: ctx,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Reject ${student.name}?', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to reject this registration?', style: GoogleFonts.inter()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error, foregroundColor: Colors.white),
            onPressed: () async {
              final repo = ref.read(libraryRepositoryProvider);
              await repo.rejectStudent(student.id);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  void _toggleFee(BuildContext ctx, WidgetRef ref, UserProfile student) async {
    final repo = ref.read(libraryRepositoryProvider);
    final adminUser = ref.read(authProvider);
    final newStatus = student.feesStatus == 'paid' ? 'due' : 'paid';
    try {
      await repo.toggleFeesStatus(student.id, adminUser!.id);
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('${student.name} marked as ${newStatus.toUpperCase()}'),
          backgroundColor: newStatus == 'paid' ? AppTheme.success : AppTheme.error,
          action: SnackBarAction(
            label: 'UNDO',
            textColor: Colors.white,
            onPressed: () async {
              await repo.toggleFeesStatus(student.id, adminUser.id);
            },
          ),
        ),
      );
    } catch (e) {
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _sendWhatsApp(BuildContext context, UserProfile student) async {
    final expiryDate = student.membershipExpiryDate ?? student.joinedDate.add(const Duration(days: 30));
    final expiry = DateFormat('dd/MM/yyyy').format(expiryDate);
    final msg = "Hello ${student.name},\n\nThis is a gentle reminder that your library membership fees are due (Expiry Date: $expiry). Please clear the dues to continue using the library services. Thank you!";
    final encodedMsg = Uri.encodeComponent(msg);
    final url = Uri.parse('https://wa.me/91${student.phone}?text=$encodedMsg');
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch WhatsApp. Is it installed?')),
        );
      }
    }
  }

  void _sendAppNotification(BuildContext context, WidgetRef ref, UserProfile student) async {
    final repo = ref.read(libraryRepositoryProvider);
    await repo.sendNotification(student.id, 'Your library fees are pending. Please clear your dues as soon as possible.');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('In-App Notification sent to ${student.name}'),
          backgroundColor: AppTheme.brandColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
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
          border: Border.all(
            color: isActive ? activeColor : AppTheme.border,
          ),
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

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppTheme.surfaceVariant, shape: BoxShape.circle),
            child: Icon(Icons.search_off_rounded, size: 36, color: AppTheme.textTertiary),
          ),
          const SizedBox(height: 16),
          Text('No students found', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text('Try adjusting your search or filters', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}
