import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';

class FeeManagementScreen extends ConsumerStatefulWidget {
  const FeeManagementScreen({super.key});

  @override
  ConsumerState<FeeManagementScreen> createState() => _FeeManagementScreenState();
}

class _FeeManagementScreenState extends ConsumerState<FeeManagementScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersStreamProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            color: AppTheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fee Management',
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Search student name, ID, or phone...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppTheme.textTertiary),
                    filled: true,
                    fillColor: AppTheme.background,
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
                  style: GoogleFonts.inter(fontSize: 14),
                ),
              ],
            ),
          ),
          Expanded(
            child: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (users) {
          final students = users.where((u) => u.role == 'student').toList();
          final filtered = students.where((u) {
            return _searchQuery.isEmpty ||
                u.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                u.phone.contains(_searchQuery) ||
                (u.studentId != null && u.studentId!.toLowerCase().contains(_searchQuery.toLowerCase()));
          }).toList();

          if (filtered.isEmpty) {
            return Center(
              child: Text(
                'No students found.',
                style: GoogleFonts.inter(color: AppTheme.textTertiary),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (ctx, i) => _FeeStudentCard(student: filtered[i]),
          );
        },
      ),
          ),
        ],
      ),
    );
  }
}

class _FeeStudentCard extends ConsumerStatefulWidget {
  final UserProfile student;

  const _FeeStudentCard({required this.student});

  @override
  ConsumerState<_FeeStudentCard> createState() => _FeeStudentCardState();
}

class _FeeStudentCardState extends ConsumerState<_FeeStudentCard> {
  final TextEditingController _amountController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.student;
    final isPaid = student.feesStatus == 'paid';
    final repo = ref.read(libraryRepositoryProvider);
    final adminId = ref.read(authProvider)?.id ?? '';

    String statusText = 'Unknown';
    if (isPaid) {
      statusText = 'Up to date';
      if (student.membershipExpiryDate != null) {
        statusText += ' (Expires ${DateFormat('MMM d, yyyy').format(student.membershipExpiryDate!)})';
      }
    } else {
      if (student.membershipExpiryDate != null) {
        final days = DateTime.now().difference(student.membershipExpiryDate!).inDays;
        statusText = 'Pending for $days days';
      } else {
        statusText = 'Pending';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.name,
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                  if (student.studentId != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'ID: ${student.studentId}',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.brandColor),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    student.phone,
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPaid ? AppTheme.successLight : AppTheme.errorLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
                child: Text(
                  isPaid ? 'PAID' : 'DUE',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPaid ? AppTheme.success : AppTheme.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            statusText,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isPaid ? AppTheme.success : AppTheme.error,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: 'Enter amount (₹)',
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: AppTheme.textTertiary),
                    filled: true,
                    fillColor: AppTheme.background,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                  ),
                  style: GoogleFonts.inter(fontSize: 14),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () async {
                  final config = ref.read(libraryConfigProvider);
                  final amtText = _amountController.text.trim();
                  final amountPaid = amtText.isEmpty ? config.monthlyFee : (double.tryParse(amtText) ?? config.monthlyFee);
                  
                  await repo.collectFee(student.id, adminId, amountPaid, config.monthlyFee);
                  
                  if (context.mounted) {
                    final daysAdded = config.monthlyFee > 0 ? ((amountPaid / config.monthlyFee) * 30).round() : 30;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Fee Collected! Membership extended by $daysAdded days.')),
                    );
                    _amountController.clear();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.success,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  elevation: 0,
                ),
                child: Text(
                  'Collect Fee',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
