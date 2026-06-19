import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';
import '../models/subscription_plan.dart';
import '../models/seat.dart';
import 'student_profile_detail_screen.dart';

class FeeManagementScreen extends ConsumerStatefulWidget {
  const FeeManagementScreen({super.key});

  @override
  ConsumerState<FeeManagementScreen> createState() => _FeeManagementScreenState();
}

class _FeeManagementScreenState extends ConsumerState<FeeManagementScreen> with SingleTickerProviderStateMixin {
  String _searchQuery = '';
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersStreamProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (users) {
          final allStudents = users.where((u) => u.role == 'student').toList();
          final paidStudents = allStudents.where((u) => u.feesStatus == 'paid').toList();
          final dueStudents = allStudents.where((u) => u.feesStatus != 'paid').toList();

          final filtered = allStudents.where((u) {
            final matchesSearch = _searchQuery.isEmpty ||
                u.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                u.phone.contains(_searchQuery) ||
                (u.studentId != null && u.studentId!.toLowerCase().contains(_searchQuery.toLowerCase()));
            
            if (!matchesSearch) return false;
            if (_tabController.index == 1) return u.feesStatus == 'paid';
            if (_tabController.index == 2) return u.feesStatus != 'paid';
            return true;
          }).toList();

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeader(allStudents.length, paidStudents.length, dueStudents.length),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: filtered.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            'No students found.',
                            style: GoogleFonts.inter(color: AppTheme.textTertiary),
                          ),
                        ),
                      )
                    : SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _FeeStudentCard(student: filtered[index]),
                            );
                          },
                          childCount: filtered.length,
                        ),
                      ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(int total, int paid, int due) {
    return Container(
      decoration: const BoxDecoration(color: AppTheme.brandDark),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fee Management',
                style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
              ),
              const SizedBox(height: 12),
              // Stats Row
              Row(
                children: [
                  _buildStatChip('Total', total.toString(), Icons.people_alt_rounded),
                  const SizedBox(width: 8),
                  _buildStatChip('Paid', paid.toString(), Icons.check_circle_rounded),
                  const SizedBox(width: 8),
                  _buildStatChip('Due', due.toString(), Icons.warning_rounded),
                ],
              ),
              const SizedBox(height: 20),

              // Search Bar
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Search by name, ID, or phone...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppTheme.textTertiary),
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  style: GoogleFonts.inter(fontSize: 14),
                ),
              ),
              const SizedBox(height: 0),
              // Tabs
              TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white.withValues(alpha: 0.6),
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                dividerColor: Colors.white.withValues(alpha: 0.2),
                tabAlignment: TabAlignment.start,
                labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 14),
                unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 14),
                tabs: const [
                  Tab(text: 'All Students'),
                  Tab(text: 'Paid'),
                  Tab(text: 'Due'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            '$title: $value',
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _FeeStudentCard extends ConsumerWidget {
  final UserProfile student;

  const _FeeStudentCard({required this.student});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPaid = student.feesStatus == 'paid';
    final initials = student.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();

    String statusText = 'Pending';
    String daysText = '';
    double progress = 0.0;

    if (isPaid) {
      statusText = 'Up to date';
      if (student.membershipExpiryDate != null) {
        final daysLeft = student.membershipExpiryDate!.difference(DateTime.now()).inDays;
        daysText = '${daysLeft > 0 ? daysLeft : 0} days left';
        // Assume 30 days max for progress
        progress = (daysLeft / 30).clamp(0.0, 1.0);
      }
    } else {
      if (student.membershipExpiryDate != null) {
        final daysOverdue = DateTime.now().difference(student.membershipExpiryDate!).inDays;
        statusText = 'Overdue by $daysOverdue days';
        progress = 1.0;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: isPaid ? Colors.transparent : AppTheme.errorLight),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentProfileDetailScreen(student: student),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 24,
                  backgroundColor: isPaid ? AppTheme.brandLight : AppTheme.errorLight,
                  child: Text(
                    initials.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isPaid ? AppTheme.brandDark : AppTheme.errorDark,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              student.name,
                              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPaid ? AppTheme.successLight : AppTheme.errorLight,
                              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                            ),
                            child: Text(
                              isPaid ? 'PAID' : 'DUE',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isPaid ? AppTheme.success : AppTheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.phone_rounded, size: 12, color: AppTheme.textTertiary),
                          const SizedBox(width: 4),
                          Text(
                            student.phone,
                            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                          ),
                          if (student.studentId != null) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.badge_rounded, size: 12, color: AppTheme.textTertiary),
                            const SizedBox(width: 4),
                            Text(
                              student.studentId!,
                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      
                      // Progress Bar & Expiry
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor: AppTheme.surfaceVariant,
                                color: isPaid ? AppTheme.success : AppTheme.error,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            isPaid ? daysText : statusText,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isPaid ? AppTheme.textSecondary : AppTheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCollectionSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _FeeCollectionSheet(student: student),
    );
  }
}

class _FeeCollectionSheet extends ConsumerStatefulWidget {
  final UserProfile student;
  const _FeeCollectionSheet({required this.student});

  @override
  ConsumerState<_FeeCollectionSheet> createState() => _FeeCollectionSheetState();
}

class _FeeCollectionSheetState extends ConsumerState<_FeeCollectionSheet> {
  final TextEditingController _amountController = TextEditingController();
  bool _isLoading = false;
  double _defaultFee = 0;
  SubscriptionPlan? _selectedPlan;

  @override
  void initState() {
    super.initState();
    // Default fee logic will be set in build
  }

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

    _defaultFee = _selectedPlan != null ? _selectedPlan!.effectivePrice : baseMonthlyPrice;
        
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
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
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
                  label: Text(plan.discount > 0 
                      ? '${plan.name} (₹${plan.effectivePrice.toStringAsFixed(0)} · ₹${plan.discount.toStringAsFixed(0)} off)' 
                      : '${plan.name} (₹${plan.price.toStringAsFixed(0)})'),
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
                        _amountController.text = plan.effectivePrice.toStringAsFixed(0);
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
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                borderSide: BorderSide.none,
              ),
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
              ? const SizedBox(
                  height: 20, width: 20, 
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                )
              : Text(
                  'Confirm Payment',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
                ),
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
    final plans = ref.read(subscriptionPlansStreamProvider).value ?? [];
    
    final studentPlan = plans.firstWhere(
      (p) => p.id == widget.student.subscriptionPlanId,
      orElse: () => SubscriptionPlan(id: '', libraryId: '', name: '', price: 0, durationDays: 30),
    );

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
      if (mounted) {
        Navigator.pop(context);
        
        final daysAdded = (_selectedPlan != null && _selectedPlan!.effectivePrice > 0)
            ? ((amountPaid / _selectedPlan!.effectivePrice) * _selectedPlan!.durationDays).round()
            : (baseMonthlyPrice > 0 ? ((amountPaid / baseMonthlyPrice) * 30).round() : 30);
            
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fee Collected! Membership extended by $daysAdded days.')),
        );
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
