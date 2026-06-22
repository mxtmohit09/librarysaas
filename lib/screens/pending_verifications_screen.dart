import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../models/payment_request.dart';

class PendingVerificationsScreen extends ConsumerWidget {
  const PendingVerificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(paymentRequestsStreamProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: Text('Pending Verifications', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 17)),
        scrolledUnderElevation: 0,
      ),
      body: requestsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.brandColor)),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (requests) {
          final pending = requests.where((r) => r.status == 'pending').toList();

          if (pending.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 64, color: AppTheme.textTertiary),
                  const SizedBox(height: 16),
                  Text('All caught up!', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  Text('No pending payments to verify.', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: pending.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final req = pending[index];
              return _PaymentRequestCard(req: req);
            },
          );
        },
      ),
    );
  }
}

class _PaymentRequestCard extends ConsumerWidget {
  final PaymentRequest req;
  const _PaymentRequestCard({required this.req});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          onTap: () => _showVerificationDialog(context, ref),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppTheme.brandLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.receipt_long_rounded, color: AppTheme.brandColor),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(req.studentName, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                      Text(req.planName ?? 'Custom Payment', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
                      const SizedBox(height: 4),
                      Text(req.formattedDate, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textTertiary)),
                    ],
                  ),
                ),
                Text('₹${req.amount.toStringAsFixed(0)}', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.success)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showVerificationDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusXl)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppTheme.brandDark,
                padding: const EdgeInsets.all(20),
                child: Text('Verify Payment', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              if (req.screenshotUrl.isNotEmpty)
                Container(
                  color: Colors.black,
                  height: 300,
                  child: Image.network(
                    req.screenshotUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (c, e, s) => const Center(child: Icon(Icons.broken_image, color: Colors.white, size: 48)),
                    loadingBuilder: (c, w, evt) {
                      if (evt == null) return w;
                      return const Center(child: CircularProgressIndicator(color: AppTheme.brandColor));
                    },
                  ),
                )
              else
                Container(
                  height: 150,
                  color: AppTheme.surfaceVariant,
                  child: const Center(child: Text('No screenshot provided')),
                ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Student: ${req.studentName}', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('Amount: ₹${req.amount.toStringAsFixed(0)}', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('Plan: ${req.planName ?? 'N/A'}', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Navigator.pop(ctx);
                              try {
                                await ref.read(libraryRepositoryProvider).rejectPaymentRequest(req);
                                messenger.showSnackBar(const SnackBar(content: Text('Payment Rejected')));
                              } catch(e) {
                                messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.error,
                              side: const BorderSide(color: AppTheme.error),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                            ),
                            child: Text('Reject', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Navigator.pop(ctx);
                              try {
                                final adminId = ref.read(authProvider)?.id ?? '';
                                final config = ref.read(libraryConfigProvider);
                                await ref.read(libraryRepositoryProvider).approvePaymentRequest(req, adminId, config.monthlyFee);
                                messenger.showSnackBar(const SnackBar(content: Text('Payment Approved & Fees Updated!')));
                              } catch(e) {
                                messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.success,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                            ),
                            child: Text('Approve', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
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
    );
  }
}
