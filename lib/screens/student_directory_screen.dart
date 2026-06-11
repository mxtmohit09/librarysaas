import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import 'seat_map_screen.dart';

class StudentDirectoryScreen extends ConsumerStatefulWidget {
  const StudentDirectoryScreen({super.key});

  @override
  ConsumerState<StudentDirectoryScreen> createState() => _StudentDirectoryScreenState();
}

class _StudentDirectoryScreenState extends ConsumerState<StudentDirectoryScreen> {
  String _search = '';
  String _filter = 'all'; // 'all', 'paid', 'due'

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersStreamProvider);
    final seatsAsync = ref.watch(seatsStreamProvider);
    final seats = seatsAsync.value ?? [];
    final adminUser = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (users) {
          final students = users.where((u) => u.role == 'student').toList();
          final filtered = students.where((u) {
            final matchSearch = _search.isEmpty ||
                u.name.toLowerCase().contains(_search.toLowerCase()) ||
                u.phone.contains(_search) ||
                (u.studentId != null && u.studentId!.toLowerCase().contains(_search.toLowerCase())) ||
                u.email.toLowerCase().contains(_search.toLowerCase());
            final matchFilter = _filter == 'all' || 
                (_filter == 'pending' ? !u.isApproved : (u.feesStatus == _filter && u.isApproved));
            return matchSearch && matchFilter;
          }).toList();

          final paidCount = students.where((u) => u.feesStatus == 'paid' && u.isApproved).length;
          final dueCount = students.where((u) => u.feesStatus == 'due' && u.isApproved).length;
          final pendingCount = students.where((u) => !u.isApproved).length;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeader(context, students.length, paidCount, dueCount, adminUser?.libraryId ?? 'N/A'),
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
                    // Filter chips
                    Row(
                      children: [
                        _FilterChip(label: 'All (${students.length})', value: 'all', current: _filter, onTap: (v) => setState(() => _filter = v)),
                        const SizedBox(width: 8),
                        if (pendingCount > 0) ...[
                          _FilterChip(label: 'Pending ($pendingCount)', value: 'pending', current: _filter, onTap: (v) => setState(() => _filter = v), color: AppTheme.warning),
                          const SizedBox(width: 8),
                        ],
                        _FilterChip(label: 'Paid ($paidCount)', value: 'paid', current: _filter, onTap: (v) => setState(() => _filter = v), color: AppTheme.success),
                        const SizedBox(width: 8),
                        _FilterChip(label: 'Due ($dueCount)', value: 'due', current: _filter, onTap: (v) => setState(() => _filter = v), color: AppTheme.error),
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

  Widget _buildHeader(BuildContext context, int total, int paid, int due, String libId) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      color: AppTheme.surface,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Students',
                    style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, letterSpacing: -0.3)),
                const SizedBox(height: 2),
                Text('$total registered · $due fees due',
                    style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.brandLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: IconButton(
              icon: const Icon(Icons.person_add_rounded, color: AppTheme.brandColor, size: 20),
              onPressed: () {
                _showAddStudentDialog(context, libId);
              },
              tooltip: 'Invite Student',
            ),
          ),
        ],
      ),
    );
  }

  void _showAddStudentDialog(BuildContext context, String libId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _AddStudentBottomSheet(libId: libId),
      ),
    );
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
    if (name.isEmpty || phone.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      await repo.addOfflineStudent(name: name, phone: phone, adminLibraryId: widget.libId, address: address.isEmpty ? null : address);
      if (mounted) Navigator.pop(context);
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
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppTheme.radiusXl),
          topRight: Radius.circular(AppTheme.radiusXl),
        ),
      ),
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
    final isPaid = student.feesStatus == 'paid';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.brandColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                initials.toUpperCase(),
                style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(student.name,
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                if (student.studentId != null) ...[
                  const SizedBox(height: 2),
                  Text('ID: ${student.studentId}',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.brandColor)),
                ],
                const SizedBox(height: 2),
                Text(student.phone,
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                if (seatLabel != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.event_seat_rounded, size: 12, color: AppTheme.textTertiary),
                      const SizedBox(width: 4),
                      Text('Seat $seatLabel',
                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textTertiary)),
                    ],
                  ),
                ],
                if (student.membershipExpiryDate != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded, 
                        size: 12, 
                        color: student.membershipExpiryDate!.isBefore(DateTime.now()) ? AppTheme.error : AppTheme.textTertiary
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Expires: ${DateFormat('MMM d, yyyy').format(student.membershipExpiryDate!)}',
                        style: GoogleFonts.inter(
                          fontSize: 12, 
                          color: student.membershipExpiryDate!.isBefore(DateTime.now()) ? AppTheme.error : AppTheme.textTertiary,
                          fontWeight: student.membershipExpiryDate!.isBefore(DateTime.now()) ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ],
                if (isAdmin && !student.isApproved) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QuickActionButton(
                        icon: Icons.check_circle_outline_rounded,
                        color: AppTheme.success,
                        label: 'Approve',
                        onTap: () => _approveStudent(context, ref, student),
                      ),
                      _QuickActionButton(
                        icon: Icons.cancel_outlined,
                        color: AppTheme.error,
                        label: 'Reject',
                        onTap: () => _rejectStudent(context, ref, student),
                      ),
                    ],
                  ),
                ] else if (isAdmin && (student.feesStatus == 'due' || (student.membershipExpiryDate?.isBefore(DateTime.now().add(const Duration(days: 7))) ?? false))) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QuickActionButton(
                        icon: Icons.chat_rounded,
                        color: const Color(0xFF25D366),
                        label: 'WhatsApp',
                        onTap: () => _sendWhatsApp(context, student),
                      ),
                      _QuickActionButton(
                        icon: Icons.notifications_active_rounded,
                        color: AppTheme.brandColor,
                        label: 'Notify',
                        onTap: () => _sendAppNotification(context, ref, student),
                      ),
                      if (student.feesStatus == 'due')
                        _QuickActionButton(
                          icon: Icons.payments_rounded,
                          color: AppTheme.success,
                          label: 'Mark Paid',
                          onTap: () => _toggleFee(context, ref, student),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          // Fee badge + toggle
          if (student.isApproved)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isPaid ? AppTheme.successLight : AppTheme.errorLight,
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    border: Border.all(
                      color: isPaid
                          ? AppTheme.success.withValues(alpha: 0.3)
                          : AppTheme.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    isPaid ? '✓ Paid' : '! Due',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isPaid ? AppTheme.success : AppTheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _approveStudent(BuildContext ctx, WidgetRef ref, UserProfile student) {
    final config = ref.read(libraryConfigProvider);
    final TextEditingController feeController = TextEditingController(text: config.monthlyFee.toStringAsFixed(0));
    
    Seat? selectedSeat;

    showDialog(
      context: ctx,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text('Approve ${student.name}', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    MaterialPageRoute(builder: (_) => const SeatMapScreen(selectionMode: true)),
                  );
                  if (seat != null) {
                    setState(() => selectedSeat = seat);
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
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() => selectedSeat = null),
                    child: Text('Clear Selection', style: GoogleFonts.inter(color: AppTheme.error, fontSize: 12)),
                  ),
                )
              ],
            ],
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
                await repo.approveStudent(student.id, feeAmount: amt, markPaid: false, seatId: selectedSeat?.id);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Due'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success, foregroundColor: Colors.white),
              onPressed: () async {
                final amt = double.tryParse(feeController.text) ?? 0;
                final repo = ref.read(libraryRepositoryProvider);
                await repo.approveStudent(student.id, feeAmount: amt, markPaid: true, seatId: selectedSeat?.id);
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
          Icon(Icons.search_off_rounded, size: 48, color: AppTheme.textTertiary.withValues(alpha: 0.5)),
          const SizedBox(height: 12),
          Text('No students found',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textTertiary)),
        ],
      ),
    );
  }
}
