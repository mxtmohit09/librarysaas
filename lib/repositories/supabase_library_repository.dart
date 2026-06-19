import 'dart:async';
import 'dart:math';
import 'dart:math' as dart_math;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'library_repository.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import '../models/subscription_plan.dart';
import '../models/fee_payment.dart';

class SupabaseLibraryRepository implements LibraryRepository {
  final SupabaseClient _client = Supabase.instance.client;
  UserProfile? _currentUser;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  Future<UserProfile?> login(String email, String password) async {
    final response = await _client.auth.signInWithPassword(email: email, password: password);
    if (response.user != null) {
      final data = await _client.from('user_profiles').select().eq('id', response.user!.id).single();
      _currentUser = UserProfile.fromJson(data);
      return _currentUser;
    }
    return null;
  }

  Future<String> _generateStudentId(String libraryId) async {
    final configData = await _client.from('library_configs').select('name').eq('library_id', libraryId).maybeSingle();
    String prefix = 'STU';
    if (configData != null && configData['name'] != null) {
      final name = configData['name'] as String;
      final words = name.trim().split(RegExp(r'\s+'));
      if (words.isNotEmpty) {
        prefix = words.take(3).map((w) => w.isNotEmpty ? w[0].toUpperCase() : '').join();
      }
      if (prefix.isEmpty) prefix = 'STU';
    }
    
    final yearStr = DateTime.now().year.toString().substring(2);
    
    final existingStudents = await _client
        .from('user_profiles')
        .select('student_id')
        .eq('library_id', libraryId)
        .like('student_id', '$prefix-$yearStr%');
        
    int maxSequence = 0;
    for (var row in existingStudents) {
      final sid = row['student_id'] as String?;
      if (sid != null && sid.startsWith('$prefix-$yearStr')) {
        final numPart = sid.substring(prefix.length + 1 + 2); 
        final num = int.tryParse(numPart);
        if (num != null && num > maxSequence) {
          maxSequence = num;
        }
      }
    }
    
    final String suffix;
    if (maxSequence == 0) {
      final rand = Random().nextInt(9000) + 1000;
      suffix = rand.toString();
    } else {
      final nextSequence = maxSequence + 1;
      suffix = nextSequence.toString().padLeft(2, '0');
    }
    
    return '$prefix-$yearStr$suffix';
  }

  @override
  Future<UserProfile?> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String? libraryId,
    bool isAdmin = false,
  }) async {
    final response = await _client.auth.signUp(
      email: email, 
      password: password,
      data: {
        'role': isAdmin ? 'admin' : 'student',
        'name': name,
        'phone': phone,
      },
    );
    if (response.user != null) {
      String? generatedLibId;
      if (isAdmin) {
        const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
        final rnd = Random();
        final shortCode = String.fromCharCodes(Iterable.generate(
            6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
        generatedLibId = 'LIB-$shortCode';
      }
      final finalLibraryId = isAdmin ? generatedLibId : libraryId;
      
      String? studentId;
      if (!isAdmin && finalLibraryId != null) {
        studentId = await _generateStudentId(finalLibraryId);
      }
      
      final userProfile = UserProfile(
        id: response.user!.id,
        name: name,
        phone: phone,
        email: email,
        role: isAdmin ? 'admin' : 'student',
        feesStatus: 'due',
        isApproved: false, // Both admins and students start as pending (false)
        libraryId: finalLibraryId,
        studentId: studentId,
      );
      await _client.from('user_profiles').upsert(userProfile.toJson());
      _currentUser = userProfile;
      return _currentUser;
    }
    return null;
  }

  @override
  Future<void> logout() async {
    await _client.auth.signOut();
    _currentUser = null;
  }

  @override
  Future<UserProfile?> retrieveSession() async {
    final session = _client.auth.currentSession;
    if (session != null) {
      final data = await _client.from('user_profiles').select().eq('id', session.user.id).single();
      _currentUser = UserProfile.fromJson(data);
      return _currentUser;
    }
    return null;
  }

  @override
  Stream<UserProfile?> watchCurrentUser(String uid) {
    return _client
        .from('user_profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((data) => data.isEmpty ? null : UserProfile.fromJson(data.first));
  }

  @override
  Future<LibraryConfig> getLibraryConfig() async {
    final currentLibId = _currentUser?.libraryId;
    print('[DEBUG] getLibraryConfig: _currentUser id=${_currentUser?.id}, role=${_currentUser?.role}, libraryId=$currentLibId');
    if (currentLibId == null || currentLibId.isEmpty) {
      print('[DEBUG] getLibraryConfig: currentLibId is null/empty, returning defaultConfig');
      return LibraryConfig.defaultConfig;
    }
    try {
      final data = await _client
          .from('library_configs')
          .select()
          .eq('library_id', currentLibId)
          .maybeSingle();
      if (data == null) {
        print('[DEBUG] getLibraryConfig: No config found for libraryId=$currentLibId. Creating a new one...');
        final defaultConfig = LibraryConfig.defaultConfig.copyWith(
          libraryId: currentLibId,
        );
        try {
          final json = defaultConfig.toJson();
          if (json['id'] == '00000000-0000-0000-0000-000000000000') {
            json.remove('id');
          }
          await _client.from('library_configs').insert(json);
          print('[DEBUG] getLibraryConfig: Inserted new defaultConfig successfully.');
        } catch (insertErr) {
          print('[DEBUG] getLibraryConfig error during insert defaultConfig: $insertErr');
        }
        return defaultConfig;
      }
      print('[DEBUG] getLibraryConfig: Found config in DB: ${data["name"]}');
      return LibraryConfig.fromJson(data);
    } catch (e) {
      print('[DEBUG] getLibraryConfig general error: $e');
      rethrow;
    }
  }

  @override
  Future<void> saveLibraryConfig(LibraryConfig config) async {
    final currentLibId = _currentUser?.libraryId ?? config.libraryId;
    print('[DEBUG] saveLibraryConfig: config.libraryId=${config.libraryId}, _currentUser.libraryId=${_currentUser?.libraryId}, currentLibId=$currentLibId');
    if (currentLibId == null || currentLibId.isEmpty) {
      print('[DEBUG] saveLibraryConfig: currentLibId is null/empty, returning early without saving.');
      return;
    }

    try {
      final data = await _client
          .from('library_configs')
          .select('id')
          .eq('library_id', currentLibId)
          .maybeSingle();

      final json = config.toJson();
      json['library_id'] = currentLibId;
      if (json['id'] == '00000000-0000-0000-0000-000000000000') {
        json.remove('id');
      }

      if (data == null) {
        print('[DEBUG] saveLibraryConfig: Inserting new config...');
        await _client.from('library_configs').insert(json);
        print('[DEBUG] saveLibraryConfig: Insert completed.');
      } else {
        final dbUuid = data['id'] as String;
        json['id'] = dbUuid;
        print('[DEBUG] saveLibraryConfig: Updating existing config with id=$dbUuid...');
        await _client.from('library_configs').update(json).eq('id', dbUuid);
        print('[DEBUG] saveLibraryConfig: Update completed.');
      }
    } catch (e) {
      print('[DEBUG] saveLibraryConfig error: $e');
      rethrow;
    }
  }

  @override
  Stream<List<Seat>> watchSeats() {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
      return Stream.value([]);
    }
    return _client
        .from('seats')
        .stream(primaryKey: ['id'])
        .eq('library_id', currentLibId)
        .map(
          (data) => data.map((e) => Seat.fromJson(e)).toList(),
        );
  }

  @override
  Stream<LibraryConfig> watchLibraryConfig() {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
      return Stream.value(LibraryConfig.defaultConfig);
    }
    return _client
        .from('library_configs')
        .stream(primaryKey: ['id'])
        .eq('library_id', currentLibId)
        .map((data) {
      if (data.isEmpty) return LibraryConfig.defaultConfig;
      return LibraryConfig.fromJson(data.first);
    });
  }

  @override
  Future<void> rebuildSeatsForFloors(List<FloorPlan> floors) async {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) return;

    // Fetch existing seats to prevent deleting seats with foreign key references
    final existingSeatsData = await _client.from('seats').select().eq('library_id', currentLibId);
    final existingSeats = (existingSeatsData as List).map((json) => Seat.fromJson(json)).toList();

    // Map existing seats by 'floorId_rowIndex_colIndex'
    final existingMap = {
      for (var s in existingSeats) '${s.floorId}_${s.rowIndex}_${s.colIndex}': s
    };

    final seatsToUpdate = <Map<String, dynamic>>[];
    final seatsToInsert = <Map<String, dynamic>>[];
    final activeSeatKeys = <String>{};

    for (var floor in floors) {
      int seatNumber = 1;
      for (int r = 0; r < floor.rows; r++) {
        for (int c = 0; c < floor.cols; c++) {
          final isBlocked = floor.blockedCells.contains('$r-$c');
          final isCabin = floor.cabinCells.contains('$r-$c');
          final isLocker = floor.lockerCells.contains('$r-$c');
          final seatType = isCabin ? 'cabin' : (isLocker ? 'locker' : 'normal');
          final seatLabel = isBlocked ? 'Blocked' : '$seatNumber';
          if (!isBlocked) {
            seatNumber++;
          }
          final key = '${floor.id}_${r}_${c}';
          activeSeatKeys.add(key);

          final existingSeat = existingMap[key];
          if (existingSeat != null) {
            // Update only if block status, label, or seat type changed, preserving other data
            if (existingSeat.isBlocked != isBlocked || 
                existingSeat.seatLabel != seatLabel || 
                existingSeat.seatType != seatType) {
              final updatedSeat = existingSeat.copyWith(
                isBlocked: isBlocked,
                seatLabel: seatLabel,
                seatType: seatType,
              );
              seatsToUpdate.add(updatedSeat.toJson());
            }
          } else {
            // New seat
            final newSeat = Seat(
              id: '',
              floorId: floor.id,
              seatLabel: seatLabel,
              rowIndex: r,
              colIndex: c,
              isBlocked: isBlocked,
              seatType: seatType,
              libraryId: currentLibId,
            );
            var json = newSeat.toJson();
            json.remove('id');
            seatsToInsert.add(json);
          }
        }
      }
    }

    if (seatsToUpdate.isNotEmpty) {
      await _client.from('seats').upsert(seatsToUpdate);
    }
    if (seatsToInsert.isNotEmpty) {
      await _client.from('seats').insert(seatsToInsert);
    }

    // Delete obsolete seats (removed from floors layout)
    final obsoleteSeatIds = existingSeats
        .where((s) => !activeSeatKeys.contains('${s.floorId}_${s.rowIndex}_${s.colIndex}'))
        .map((s) => s.id)
        .toList();

    if (obsoleteSeatIds.isNotEmpty) {
      await _client.from('seats').delete().inFilter('id', obsoleteSeatIds);
    }
  }

  @override
  Future<void> assignSeat({
    required String seatId,
    required String studentId,
    required String studentName,
    required String studentPhone,
    required String adminUserId,
  }) async {
    final user = await _client.from('user_profiles').select('fees_status').eq('id', studentId).single();
    final feesStatus = user['fees_status'] as String? ?? 'due';

    await _client.from('seats').update({
      'assigned_student_id': studentId,
      'assigned_student_name': studentName,
      'assigned_student_phone': studentPhone,
      'fees_status': feesStatus,
    }).eq('id', seatId);
  }

  @override
  Future<void> unassignSeat({
    required String seatId,
    required String adminUserId,
  }) async {
    final seatData = await _client.from('seats').select('current_student_id').eq('id', seatId).single();
    final currentStudentId = seatData['current_student_id'];

    await _client.from('seats').update({
      'assigned_student_id': null,
      'assigned_student_name': null,
      'assigned_student_phone': null,
      if (currentStudentId == null) 'fees_status': null,
    }).eq('id', seatId);
  }

  @override
  Future<void> swapSeats({
    required String seatId1,
    required String seatId2,
    required String adminUserId,
  }) async {
    final seat1Data = await _client.from('seats').select().eq('id', seatId1).single();
    final seat2Data = await _client.from('seats').select().eq('id', seatId2).single();

    final s1AssignedId = seat1Data['assigned_student_id'];
    final s1AssignedName = seat1Data['assigned_student_name'];
    final s1AssignedPhone = seat1Data['assigned_student_phone'];
    final s1FeesStatus = seat1Data['fees_status'];

    await _client.from('seats').update({
      'assigned_student_id': seat2Data['assigned_student_id'],
      'assigned_student_name': seat2Data['assigned_student_name'],
      'assigned_student_phone': seat2Data['assigned_student_phone'],
      'fees_status': seat2Data['fees_status'],
    }).eq('id', seatId1);

    await _client.from('seats').update({
      'assigned_student_id': s1AssignedId,
      'assigned_student_name': s1AssignedName,
      'assigned_student_phone': s1AssignedPhone,
      'fees_status': s1FeesStatus,
    }).eq('id', seatId2);
  }

  @override
  Future<void> checkIn({
    required String seatId,
    required String studentId,
    required String studentName,
    required String studentPhone,
    required String shift,
    required String checkedInByUserId,
  }) async {
    final now = DateTime.now().toIso8601String();
    
    final user = await _client.from('user_profiles').select('fees_status').eq('id', studentId).single();
    final feesStatus = user['fees_status'] as String? ?? 'due';

    // Update Seat
    await _client.from('seats').update({
      'current_student_id': studentId,
      'current_student_name': studentName,
      'current_student_phone': studentPhone,
      'check_in_time': now,
      'shift': shift,
      'fees_status': feesStatus,
    }).eq('id', seatId);

    // Get Admin Name
    String checkedInByName = 'Self';
    if (checkedInByUserId != studentId) {
       final adminData = await _client.from('user_profiles').select('name').eq('id', checkedInByUserId).single();
       checkedInByName = adminData['name'] ?? 'Admin';
    }

    final seatData = await _client.from('seats').select('seat_label').eq('id', seatId).single();

    // Create Log
    await _client.from('check_in_logs').insert({
      'library_id': _currentUser?.libraryId,
      'seat_id': seatId,
      'seat_label': seatData['seat_label'],
      'student_id': studentId,
      'student_name': studentName,
      'student_phone': studentPhone,
      'check_in_time': now,
      'checked_in_by_name': checkedInByName,
      'action': 'check_in',
    });
  }

  @override
  Future<void> checkOut({
    required String seatId,
    required String checkedOutByUserId,
  }) async {
    final now = DateTime.now().toIso8601String();
    final seatData = await _client.from('seats').select().eq('id', seatId).single();
    final studentId = seatData['current_student_id'];

    if (studentId == null) return;

    // Get assigned student's status to revert to, if any
    String? assignedFeesStatus;
    final assignedStudentId = seatData['assigned_student_id'];
    if (assignedStudentId != null) {
      final user = await _client.from('user_profiles').select('fees_status').eq('id', assignedStudentId).single();
      assignedFeesStatus = user['fees_status'] as String?;
    }

    // Update Seat
    await _client.from('seats').update({
      'current_student_id': null,
      'current_student_name': null,
      'current_student_phone': null,
      'check_in_time': null,
      'shift': null,
      'fees_status': assignedFeesStatus,
    }).eq('id', seatId);

    // Get Admin Name
    String checkedOutByName = 'Self';
    if (checkedOutByUserId != studentId) {
       final adminData = await _client.from('user_profiles').select('name').eq('id', checkedOutByUserId).single();
       checkedOutByName = adminData['name'] ?? 'Admin';
    }

    // Close Log
    final logData = await _client.from('check_in_logs')
        .select()
        .eq('seat_id', seatId)
        .eq('student_id', studentId)
        .eq('action', 'check_in')
        .isFilter('check_out_time', null)
        .order('check_in_time', ascending: false)
        .limit(1);

    if (logData.isNotEmpty) {
      await _client.from('check_in_logs').update({
        'check_out_time': now,
        'checked_out_by_name': checkedOutByName,
      }).eq('id', logData.first['id']);
    }
  }

  @override
  Future<void> checkoutAll(String adminUserId) async {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) return;

    final occupiedSeats = await _client
        .from('seats')
        .select()
        .eq('library_id', currentLibId)
        .not('current_student_id', 'is', null);

    for (var seat in occupiedSeats) {
      final seatId = seat['id'] as String;
      await checkOut(seatId: seatId, checkedOutByUserId: adminUserId);
    }
  }

  @override
  Future<void> toggleFeesStatus(String studentId, String adminUserId) async {
    final user = await _client.from('user_profiles').select('fees_status, membership_expiry_date, subscription_plan_id').eq('id', studentId).single();
    final newStatus = user['fees_status'] == 'paid' ? 'due' : 'paid';

    final updateData = <String, dynamic>{'fees_status': newStatus};
    if (newStatus == 'paid') {
      final currentExpiryStr = user['membership_expiry_date'] as String?;
      DateTime baseDate = DateTime.now();
      if (currentExpiryStr != null) {
        final parsed = DateTime.parse(currentExpiryStr);
        if (parsed.isAfter(baseDate)) {
          baseDate = parsed;
        }
      }
      
      int durationDays = 30;
      final subPlanId = user['subscription_plan_id'] as String?;
      if (subPlanId != null && subPlanId.isNotEmpty) {
        final planData = await _client
            .from('subscription_plans')
            .select('duration_days')
            .eq('id', subPlanId)
            .maybeSingle();
        if (planData != null && planData['duration_days'] != null) {
          durationDays = planData['duration_days'] as int;
        }
      }
      updateData['membership_expiry_date'] = baseDate.add(Duration(days: durationDays)).toIso8601String();
    }

    await _client.from('user_profiles').update(updateData).eq('id', studentId);

    // Sync seats table where this student is assigned
    await _client.from('seats').update({'fees_status': newStatus}).eq('assigned_student_id', studentId);
  }

  @override
  Future<void> collectFee(String studentId, String adminUserId, double amountPaid, double monthlyFee, {String? newPlanId, String? newPlanName}) async {
    final user = await _client.from('user_profiles').select('name, library_id, subscription_plan_name, membership_expiry_date, subscription_plan_id').eq('id', studentId).single();
    final studentName = user['name'] as String? ?? 'Unknown';
    final currentExpiryStr = user['membership_expiry_date'] as String?;
    
    DateTime baseDate = DateTime.now();
    if (currentExpiryStr != null) {
      final parsed = DateTime.parse(currentExpiryStr);
      if (parsed.isAfter(baseDate)) {
        baseDate = parsed;
      }
    }
    
    int daysToAdd = 30;
    final subPlanId = newPlanId ?? user['subscription_plan_id'] as String?;
    if (subPlanId != null && subPlanId.isNotEmpty) {
      final planData = await _client
          .from('subscription_plans')
          .select('duration_days, price')
          .eq('id', subPlanId)
          .maybeSingle();
      if (planData != null) {
        final planPrice = (planData['price'] as num).toDouble();
        final planDuration = planData['duration_days'] as int;
        if (planPrice > 0) {
          daysToAdd = ((amountPaid / planPrice) * planDuration).round();
        } else {
          daysToAdd = planDuration;
        }
      }
    } else {
      daysToAdd = monthlyFee > 0 ? ((amountPaid / monthlyFee) * 30).round() : 30;
    }

    final updateData = <String, dynamic>{
      'fees_status': 'paid',
      'membership_expiry_date': baseDate.add(Duration(days: daysToAdd)).toIso8601String(),
    };
    if (newPlanId != null) {
      updateData['subscription_plan_id'] = newPlanId;
      updateData['subscription_plan_name'] = newPlanName;
    }

    await _client.from('user_profiles').update(updateData).eq('id', studentId);
    await _client.from('seats').update({'fees_status': 'paid'}).eq('assigned_student_id', studentId);

    // Insert payment history log
    try {
      final adminProfile = await _client.from('user_profiles').select('name').eq('id', adminUserId).maybeSingle();
      final adminName = adminProfile != null ? adminProfile['name'] as String? ?? 'Admin' : 'Admin';
      
      await _client.from('fee_payments').insert({
        'library_id': _currentUser?.libraryId ?? user['library_id'] ?? '',
        'student_id': studentId,
        'student_name': studentName,
        'amount': amountPaid,
        'plan_name': newPlanName ?? user['subscription_plan_name'] ?? 'Monthly Subscription',
        'paid_date': DateTime.now().toIso8601String(),
        'collected_by': adminName,
      });
      print('[DEBUG] collectFee: Logged fee payment to database successfully.');
    } catch (paymentErr) {
      print('[DEBUG] collectFee: Failed to log payment transaction (likely table fee_payments is missing): $paymentErr');
    }
  }

  @override
  Future<void> toggleSeatBlocked(String seatId, String adminUserId) async {
    final seat = await _client.from('seats').select('is_blocked').eq('id', seatId).single();
    final isBlocked = seat['is_blocked'] ?? false;
    await _client.from('seats').update({'is_blocked': !isBlocked}).eq('id', seatId);
  }

  @override
  Future<void> sendNotification(String studentId, String message) async {
    final data = await _client.from('user_profiles').select('notifications').eq('id', studentId).maybeSingle();
    if (data == null) return;
    
    final currentNotifs = List<String>.from(data['notifications'] ?? []);
    currentNotifs.insert(0, message);
    
    await _client.from('user_profiles').update({
      'notifications': currentNotifs,
    }).eq('id', studentId);
  }

  @override
  Future<void> clearNotifications(String studentId) async {
    await _client.from('user_profiles').update({
      'notifications': [],
    }).eq('id', studentId);
  }

  @override
  Future<void> approveStudent(
    String studentId, {
    double feeAmount = 0,
    bool markPaid = true,
    String? seatId,
    String? subscriptionPlanId,
    String? subscriptionPlanName,
  }) async {
    final now = DateTime.now();
    int durationDays = 30;
    if (subscriptionPlanId != null) {
      final planData = await _client
          .from('subscription_plans')
          .select('duration_days')
          .eq('id', subscriptionPlanId)
          .maybeSingle();
      if (planData != null && planData['duration_days'] != null) {
        durationDays = planData['duration_days'] as int;
      }
    }
    final expiryDate = now.add(Duration(days: durationDays));

    await _client.from('user_profiles').update({
      'is_approved': true,
      'fees_status': markPaid ? 'paid' : 'due',
      'membership_expiry_date': expiryDate.toIso8601String(),
      'subscription_plan_id': subscriptionPlanId,
      'subscription_plan_name': subscriptionPlanName,
    }).eq('id', studentId);

    if (seatId != null) {
      final studentData = await _client.from('user_profiles').select().eq('id', studentId).single();
      final adminId = _client.auth.currentUser?.id ?? '';
      await assignSeat(
        seatId: seatId,
        studentId: studentId,
        studentName: studentData['name'] ?? 'Unknown',
        studentPhone: studentData['phone'] ?? '',
        adminUserId: adminId,
      );
    }
  }

  @override
  Future<void> rejectStudent(String studentId) async {
    await _client.from('user_profiles').update({
      'is_approved': false,
      'library_id': null,
    }).eq('id', studentId);
  }

  @override
  Future<void> addOfflineStudent({
    required String name,
    required String phone,
    required String adminLibraryId,
    String? address,
    String? subscriptionPlanId,
    String? subscriptionPlanName,
    String? seatId,
    double? feeAmountPaid,
  }) async {
    final random = dart_math.Random();
    String hex(int length) => List.generate(length, (_) => random.nextInt(16).toRadixString(16)).join();
    final offlineId = '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
    
    final studentId = await _generateStudentId(adminLibraryId);

    DateTime? expiryDate;
    if (subscriptionPlanId != null) {
      final planData = await _client
          .from('subscription_plans')
          .select('duration_days')
          .eq('id', subscriptionPlanId)
          .maybeSingle();
      if (planData != null && planData['duration_days'] != null) {
        final durationDays = planData['duration_days'] as int;
        expiryDate = DateTime.now().add(Duration(days: durationDays));
      }
    }

    await _client.from('user_profiles').insert({
      'id': offlineId,
      'name': name,
      'phone': phone,
      'email': '$offlineId@offline.local',
      'role': 'student',
      'library_id': adminLibraryId,
      'is_approved': true,
      'fees_status': feeAmountPaid != null ? 'paid' : 'due',
      'address': address,
      'joined_date': DateTime.now().toIso8601String(),
      'student_id': studentId,
      'subscription_plan_id': subscriptionPlanId,
      'subscription_plan_name': subscriptionPlanName,
      if (expiryDate != null) 'membership_expiry_date': expiryDate.toIso8601String(),
    });

    if (seatId != null) {
      await assignSeat(
        seatId: seatId,
        studentId: offlineId,
        studentName: name,
        studentPhone: phone,
        adminUserId: _currentUser?.id ?? '',
      );
    }

    if (feeAmountPaid != null) {
      try {
        await _client.from('fee_payments').insert({
          'library_id': adminLibraryId,
          'student_id': offlineId,
          'student_name': name,
          'amount': feeAmountPaid,
          'plan_name': subscriptionPlanName ?? 'Initial Subscription',
          'paid_date': DateTime.now().toIso8601String(),
          'collected_by': _currentUser?.name ?? 'Admin',
        });
      } catch (e) {
        print('[DEBUG] addOfflineStudent: Failed to insert fee_payment: $e');
      }
    }
  }

  @override
  Stream<List<CheckInLog>> watchActivityLogs() {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
      return Stream.value([]);
    }
    return _client
        .from('check_in_logs')
        .stream(primaryKey: ['id'])
        .eq('library_id', currentLibId)
        .map(
          (data) => data.map((e) => CheckInLog.fromJson(e)).toList(),
        );
  }

  @override
  Stream<List<UserProfile>> watchUsers() {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
      return Stream.value([]);
    }
    return _client
        .from('user_profiles')
        .stream(primaryKey: ['id'])
        .eq('library_id', currentLibId)
        .map(
          (data) => data.map((e) => UserProfile.fromJson(e)).toList(),
        );
  }

  @override
  Future<void> deleteStudent(String studentId) async {
    // 1. Clear seat assignments where the student is assigned
    await _client.from('seats').update({
      'assigned_student_id': null,
      'assigned_student_name': null,
      'assigned_student_phone': null,
      'fees_status': null,
    }).eq('assigned_student_id', studentId);

    // 2. Clear current check-in where the student is checked in
    await _client.from('seats').update({
      'current_student_id': null,
      'current_student_name': null,
      'current_student_phone': null,
      'check_in_time': null,
      'shift': null,
    }).eq('current_student_id', studentId);

    // 3. Delete the profile record from user_profiles table
    await _client.from('user_profiles').delete().eq('id', studentId);
  }

  @override
  Stream<List<SubscriptionPlan>> watchSubscriptionPlans() {
    final currentLibId = _currentUser?.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
      return Stream.value([]);
    }
    return _client
        .from('subscription_plans')
        .stream(primaryKey: ['id'])
        .eq('library_id', currentLibId)
        .map(
          (data) => data.map((e) => SubscriptionPlan.fromJson(e)).toList(),
        );
  }

  @override
  Future<void> saveSubscriptionPlan(SubscriptionPlan plan) async {
    final json = plan.toJson();
    if (json['id'].isEmpty) {
      json.remove('id');
      await _client.from('subscription_plans').insert(json);
    } else {
      await _client.from('subscription_plans').update(json).eq('id', plan.id);
    }
  }

  @override
  Future<void> deleteSubscriptionPlan(String planId) async {
    await _client.from('subscription_plans').delete().eq('id', planId);
  }

  @override
  Future<void> updateStudentProfile({
    required String studentId,
    required String name,
    required String phone,
    String? address,
    String? collegiateId,
  }) async {
    await _client.from('user_profiles').update({
      'name': name,
      'phone': phone,
      'address': address,
      'student_id': collegiateId,
    }).eq('id', studentId);

    // Update assigned student details in seats table
    await _client.from('seats').update({
      'assigned_student_name': name,
      'assigned_student_phone': phone,
    }).eq('assigned_student_id', studentId);

    // Update current occupant details in seats table
    await _client.from('seats').update({
      'current_student_name': name,
      'current_student_phone': phone,
    }).eq('current_student_id', studentId);
  }

  @override
  Stream<List<FeePayment>> watchFeePayments(String studentId) {
    return _client
        .from('fee_payments')
        .stream(primaryKey: ['id'])
        .eq('student_id', studentId)
        .map(
          (data) => data.map((e) => FeePayment.fromJson(e)).toList()
            ..sort((a, b) => b.paidDate.compareTo(a.paidDate)),
        )
        .handleError((err) {
          print('[DEBUG] watchFeePayments stream error: $err');
          return <FeePayment>[];
        });
  }
}
