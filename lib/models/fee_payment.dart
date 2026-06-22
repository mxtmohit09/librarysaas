class FeePayment {
  final String id;
  final String libraryId;
  final String studentId;
  final String studentName;
  final double amount;
  final String? planName;
  final DateTime paidDate;
  final String collectedBy;

  final DateTime? requestedAt;

  FeePayment({
    required this.id,
    required this.libraryId,
    required this.studentId,
    required this.studentName,
    required this.amount,
    this.planName,
    required this.paidDate,
    required this.collectedBy,
    this.requestedAt,
  });

  factory FeePayment.fromJson(Map<String, dynamic> json) {
    return FeePayment(
      id: json['id'] as String,
      libraryId: json['library_id'] as String,
      studentId: json['student_id'] as String,
      studentName: json['student_name'] as String,
      amount: (json['amount'] as num).toDouble(),
      planName: json['plan_name'] as String?,
      paidDate: DateTime.parse(json['paid_date'] as String).toLocal(),
      collectedBy: json['collected_by'] as String? ?? 'Admin',
      requestedAt: json['requested_at'] != null ? DateTime.parse(json['requested_at'] as String).toLocal() : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'library_id': libraryId,
      'student_id': studentId,
      'student_name': studentName,
      'amount': amount,
      'plan_name': planName,
      'paid_date': paidDate.toIso8601String(),
      'collected_by': collectedBy,
      if (requestedAt != null) 'requested_at': requestedAt!.toIso8601String(),
    };
  }
}
