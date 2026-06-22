import 'package:intl/intl.dart';

class PaymentRequest {
  final String id;
  final String libraryId;
  final String studentId;
  final String studentName;
  final String? planId;
  final String? planName;
  final double amount;
  final String screenshotUrl;
  final String status;
  final DateTime createdAt;

  const PaymentRequest({
    required this.id,
    required this.libraryId,
    required this.studentId,
    required this.studentName,
    this.planId,
    this.planName,
    required this.amount,
    required this.screenshotUrl,
    required this.status,
    required this.createdAt,
  });

  factory PaymentRequest.fromJson(Map<String, dynamic> json) {
    return PaymentRequest(
      id: json['id'] as String,
      libraryId: json['library_id'] as String,
      studentId: json['student_id'] as String,
      studentName: json['student_name'] as String,
      planId: json['plan_id'] as String?,
      planName: json['plan_name'] as String?,
      amount: (json['amount'] as num).toDouble(),
      screenshotUrl: json['screenshot_url'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'library_id': libraryId,
      'student_id': studentId,
      'student_name': studentName,
      'plan_id': planId,
      'plan_name': planName,
      'amount': amount,
      'screenshot_url': screenshotUrl,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  String get formattedDate => DateFormat('dd MMM yyyy, h:mm a').format(createdAt);
}
