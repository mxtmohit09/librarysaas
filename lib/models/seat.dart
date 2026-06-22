class Seat {
  final String id;
  final String floorId;
  final String seatLabel;
  final int rowIndex;
  final int colIndex;
  final bool isBlocked;
  final String seatType; // 'normal', 'cabin', 'locker'

  // ── Permanent Assignment (set by admin) ──
  final String? assignedStudentId;
  final String? assignedStudentName;
  final String? assignedStudentPhone;

  // ── Daily Attendance (check-in / check-out) ──
  final String? currentStudentId;
  final String? currentStudentName;
  final String? currentStudentPhone;
  final DateTime? checkInTime;
  final String? shift; // 'morning', 'evening', 'full_day'
  final String? feesStatus; // 'due' or 'paid'
  final String? libraryId;

  Seat({
    required this.id,
    required this.floorId,
    required this.seatLabel,
    required this.rowIndex,
    required this.colIndex,
    this.isBlocked = false,
    this.seatType = 'normal',
    this.assignedStudentId,
    this.assignedStudentName,
    this.assignedStudentPhone,
    this.currentStudentId,
    this.currentStudentName,
    this.currentStudentPhone,
    this.checkInTime,
    this.shift,
    this.feesStatus,
    this.libraryId,
  });

  factory Seat.fromJson(Map<String, dynamic> json) {
    return Seat(
      id: json['id'] as String,
      floorId: json['floor_id'] as String,
      seatLabel: json['seat_label'] as String,
      rowIndex: json['row_index'] as int,
      colIndex: json['col_index'] as int,
      isBlocked: json['is_blocked'] as bool? ?? false,
      seatType: json['seat_type'] as String? ?? 'normal',
      assignedStudentId: json['assigned_student_id'] as String?,
      assignedStudentName: json['assigned_student_name'] as String?,
      assignedStudentPhone: json['assigned_student_phone'] as String?,
      currentStudentId: json['current_student_id'] as String?,
      currentStudentName: json['current_student_name'] as String?,
      currentStudentPhone: json['current_student_phone'] as String?,
      checkInTime: json['check_in_time'] != null 
          ? DateTime.parse(json['check_in_time'] as String).toLocal() 
          : null,
      shift: json['shift'] as String?,
      feesStatus: json['fees_status'] as String?,
      libraryId: json['library_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = {
      'id': id,
      'floor_id': floorId,
      'seat_label': seatLabel,
      'row_index': rowIndex,
      'col_index': colIndex,
      'is_blocked': isBlocked,
      'seat_type': seatType,
      'assigned_student_id': assignedStudentId,
      'assigned_student_name': assignedStudentName,
      'assigned_student_phone': assignedStudentPhone,
      'current_student_id': currentStudentId,
      'current_student_name': currentStudentName,
      'current_student_phone': currentStudentPhone,
      'check_in_time': checkInTime?.toUtc().toIso8601String(),
      'shift': shift,
      'fees_status': feesStatus,
      'library_id': libraryId,
    };
    if (id.isEmpty) {
      map.remove('id');
    }
    return map;
  }

  /// Seat has a permanent owner assigned by admin
  bool get isAssigned => assignedStudentId != null;

  /// Student is physically present (checked in)
  bool get isOccupied => currentStudentId != null;

  /// Assigned but student hasn't checked in today
  bool get isAssignedAbsent => isAssigned && !isOccupied;

  /// Assigned AND student is currently checked in
  bool get isAssignedPresent => isAssigned && isOccupied;

  Seat copyWith({
    String? id,
    String? floorId,
    String? seatLabel,
    int? rowIndex,
    int? colIndex,
    bool? isBlocked,
    String? seatType,
    String? Function()? assignedStudentId,
    String? Function()? assignedStudentName,
    String? Function()? assignedStudentPhone,
    String? Function()? currentStudentId,
    String? Function()? currentStudentName,
    String? Function()? currentStudentPhone,
    DateTime? Function()? checkInTime,
    String? Function()? shift,
    String? Function()? feesStatus,
    String? Function()? libraryId,
  }) {
    return Seat(
      id: id ?? this.id,
      floorId: floorId ?? this.floorId,
      seatLabel: seatLabel ?? this.seatLabel,
      rowIndex: rowIndex ?? this.rowIndex,
      colIndex: colIndex ?? this.colIndex,
      isBlocked: isBlocked ?? this.isBlocked,
      seatType: seatType ?? this.seatType,
      assignedStudentId: assignedStudentId != null ? assignedStudentId() : this.assignedStudentId,
      assignedStudentName: assignedStudentName != null ? assignedStudentName() : this.assignedStudentName,
      assignedStudentPhone: assignedStudentPhone != null ? assignedStudentPhone() : this.assignedStudentPhone,
      currentStudentId: currentStudentId != null ? currentStudentId() : this.currentStudentId,
      currentStudentName: currentStudentName != null ? currentStudentName() : this.currentStudentName,
      currentStudentPhone: currentStudentPhone != null ? currentStudentPhone() : this.currentStudentPhone,
      checkInTime: checkInTime != null ? checkInTime() : this.checkInTime,
      shift: shift != null ? shift() : this.shift,
      feesStatus: feesStatus != null ? feesStatus() : this.feesStatus,
      libraryId: libraryId != null ? libraryId() : this.libraryId,
    );
  }
}
