class UserProfile {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String role; // 'student' or 'admin'
  final String feesStatus; // 'due' or 'paid'
  final bool isApproved; // true for approved, false for pending
  final DateTime? membershipExpiryDate;
  final DateTime joinedDate;
  final List<String> notifications;
  final String? libraryId;
  final String? address;
  final String? studentId;
  final String? subscriptionPlanId;
  final String? subscriptionPlanName;

  UserProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.role,
    required this.feesStatus,
    this.isApproved = false,
    this.membershipExpiryDate,
    DateTime? joinedDate,
    this.notifications = const [],
    this.libraryId,
    this.address,
    this.studentId,
    this.subscriptionPlanId,
    this.subscriptionPlanName,
  }) : joinedDate = joinedDate ?? DateTime.now();

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      email: json['email'] as String,
      role: json['role'] as String? ?? 'student',
      feesStatus: json['fees_status'] as String? ?? 'due',
      isApproved: json['is_approved'] as bool? ?? false,
      membershipExpiryDate: json['membership_expiry_date'] != null 
          ? DateTime.parse(json['membership_expiry_date'] as String) 
          : null,
      joinedDate: json['joined_date'] != null 
          ? DateTime.parse(json['joined_date'] as String) 
          : null,
      notifications: (json['notifications'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
      libraryId: json['library_id'] as String?,
      address: json['address'] as String?,
      studentId: json['student_id'] as String?,
      subscriptionPlanId: json['subscription_plan_id'] as String?,
      subscriptionPlanName: json['subscription_plan_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'role': role,
      'fees_status': feesStatus,
      'is_approved': isApproved,
      'membership_expiry_date': membershipExpiryDate?.toIso8601String(),
      'joined_date': joinedDate.toIso8601String(),
      'notifications': notifications,
      'library_id': libraryId,
      'address': address,
      'student_id': studentId,
      'subscription_plan_id': subscriptionPlanId,
      'subscription_plan_name': subscriptionPlanName,
    };
  }


  UserProfile copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? role,
    String? feesStatus,
    bool? isApproved,
    DateTime? membershipExpiryDate,
    DateTime? joinedDate,
    List<String>? notifications,
    String? libraryId,
    String? address,
    String? studentId,
    String? subscriptionPlanId,
    String? subscriptionPlanName,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      feesStatus: feesStatus ?? this.feesStatus,
      isApproved: isApproved ?? this.isApproved,
      membershipExpiryDate: membershipExpiryDate ?? this.membershipExpiryDate,
      joinedDate: joinedDate ?? this.joinedDate,
      notifications: notifications ?? this.notifications,
      libraryId: libraryId ?? this.libraryId,
      address: address ?? this.address,
      studentId: studentId ?? this.studentId,
      subscriptionPlanId: subscriptionPlanId ?? this.subscriptionPlanId,
      subscriptionPlanName: subscriptionPlanName ?? this.subscriptionPlanName,
    );
  }
}
