class CheckInLog {
  final String id;
  final String seatId;
  final String seatLabel;
  final String studentId;
  final String studentName;
  final String studentPhone;
  final DateTime checkInTime; // reused as timestamp for all actions
  final DateTime? checkOutTime;
  final String checkedInByName;
  final String? checkedOutByName;
  /// Action type: 'check_in', 'check_out', 'assign', 'unassign', 'swap'
  final String action;
  final String? libraryId;

  CheckInLog({
    required this.id,
    required this.seatId,
    required this.seatLabel,
    required this.studentId,
    required this.studentName,
    required this.studentPhone,
    required this.checkInTime,
    this.checkOutTime,
    required this.checkedInByName,
    this.checkedOutByName,
    this.action = 'check_in',
    this.libraryId,
  });

  factory CheckInLog.fromJson(Map<String, dynamic> json) {
    return CheckInLog(
      id: json['id'] as String,
      seatId: json['seat_id'] as String,
      seatLabel: json['seat_label'] as String,
      studentId: json['student_id'] as String,
      studentName: json['student_name'] as String,
      studentPhone: json['student_phone'] as String,
      checkInTime: DateTime.parse(json['check_in_time'] as String).toLocal(),
      checkOutTime: json['check_out_time'] != null 
          ? DateTime.parse(json['check_out_time'] as String).toLocal() 
          : null,
      checkedInByName: json['checked_in_by_name'] as String,
      checkedOutByName: json['checked_out_by_name'] as String?,
      action: json['action'] as String? ?? 'check_in',
      libraryId: json['library_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seat_id': seatId,
      'seat_label': seatLabel,
      'student_id': studentId,
      'student_name': studentName,
      'student_phone': studentPhone,
      'check_in_time': checkInTime.toUtc().toIso8601String(),
      'check_out_time': checkOutTime?.toUtc().toIso8601String(),
      'checked_in_by_name': checkedInByName,
      'checked_out_by_name': checkedOutByName,
      'action': action,
      'library_id': libraryId,
    };
  }

  bool get isActive => checkOutTime == null && (action == 'check_in');

  CheckInLog copyWith({
    String? id,
    String? seatId,
    String? seatLabel,
    String? studentId,
    String? studentName,
    String? studentPhone,
    DateTime? checkInTime,
    DateTime? Function()? checkOutTime,
    String? checkedInByName,
    String? Function()? checkedOutByName,
    String? action,
    String? libraryId,
  }) {
    return CheckInLog(
      id: id ?? this.id,
      seatId: seatId ?? this.seatId,
      seatLabel: seatLabel ?? this.seatLabel,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      studentPhone: studentPhone ?? this.studentPhone,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime != null ? checkOutTime() : this.checkOutTime,
      checkedInByName: checkedInByName ?? this.checkedInByName,
      checkedOutByName: checkedOutByName != null ? checkedOutByName() : this.checkedOutByName,
      action: action ?? this.action,
      libraryId: libraryId ?? this.libraryId,
    );
  }
}
