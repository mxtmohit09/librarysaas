import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:math';
import 'dart:math' as dart_math;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'library_repository.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import '../models/subscription_plan.dart';
import '../models/fee_payment.dart';
import '../models/payment_request.dart';

class SupabaseLibraryRepository implements LibraryRepository {
  final SupabaseClient _client = Supabase.instance.client;
  UserProfile? _currentUser;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  Future<UserProfile?> login(String email, String password) async {
    final response = await _client.auth.signInWithPassword(email: email, password: password);
    if (response.user != null) {
      final prefs = await SharedPreferences.getInstance();
      final pendingProfileStr = prefs.getString('pending_user_profile');
      
      if (pendingProfileStr != null) {
        try {
          final pendingProfileData = jsonDecode(pendingProfileStr);
          pendingProfileData['id'] = response.user!.id;
          
          await _client.from('user_profiles').upsert(pendingProfileData);
          await prefs.remove('pending_user_profile');
          
          final libId = pendingProfileData['library_id'];
          final name = pendingProfileData['name'];
          if (libId != null && pendingProfileData['role'] != 'admin') {
            await sendNotificationToAdmins(libId, 'New student $name registered and is awaiting approval.');
          }
        } catch (e) {
          debugPrint('Error uploading pending profile: $e');
        }
      }
      
      final data = await _client.from('user_profiles').select().eq('id', response.user!.id).single();
      final profile = UserProfile.fromJson(data);
      if (profile.isDeleted) {
        await logout();
        throw const AuthException(
          'Your account has been deleted or deactivated. Please contact the administrator.',
          statusCode: 'account_deactivated',
        );
      }
      _currentUser = profile;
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
    
    // Check if other libraries use a similar prefix to avoid global collisions
    final otherPrefixes = <String>{};
    try {
      final otherStudentsData = await _client
          .from('user_profiles')
          .select('student_id')
          .neq('library_id', libraryId)
          .like('student_id', '$prefix%');
          
      for (var row in otherStudentsData) {
        final sid = row['student_id'] as String?;
        if (sid != null) {
          final parts = sid.split('-');
          if (parts.isNotEmpty) {
            otherPrefixes.add(parts.first);
          }
        }
      }
    } catch (_) {
      // Fallback if RLS blocks reading other libraries' data
    }
    
    String finalPrefix = prefix;
    if (otherPrefixes.contains(prefix)) {
      int i = 1;
      while (otherPrefixes.contains('$prefix$i')) {
        i++;
      }
      finalPrefix = '$prefix$i';
    }
    
    final existingStudents = await _client
        .from('user_profiles')
        .select('student_id')
        .eq('library_id', libraryId)
        .like('student_id', '$finalPrefix-$yearStr%');
        
    int maxSequence = 0;
    for (var row in existingStudents) {
      final sid = row['student_id'] as String?;
      if (sid != null && sid.startsWith('$finalPrefix-$yearStr')) {
        final numPart = sid.substring(finalPrefix.length + 1 + 2); 
        final num = int.tryParse(numPart);
        if (num != null && num > maxSequence) {
          maxSequence = num;
        }
      }
    }
    
    final nextSequence = maxSequence + 1;
    final suffix = nextSequence.toString().padLeft(2, '0');
    
    return '$finalPrefix-$yearStr$suffix';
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
    String? finalLibraryId = libraryId;
    if (isAdmin) {
      bool isUnique = false;
      while (!isUnique) {
        const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
        final rnd = Random();
        final shortCode = String.fromCharCodes(Iterable.generate(
            6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
        finalLibraryId = 'LIB-$shortCode';
        
        try {
          final existing = await _client
              .from('library_configs')
              .select('id')
              .eq('library_id', finalLibraryId)
              .maybeSingle();
          if (existing == null) {
            isUnique = true;
          }
        } catch (_) {
          isUnique = true; // Fallback to proceed if database check throws an error
        }
      }
    }
    
    String? studentId;
    if (!isAdmin && finalLibraryId != null) {
      studentId = await _generateStudentId(finalLibraryId);
    }

    final response = await _client.auth.signUp(
      email: email, 
      password: password,
      data: {
        'role': isAdmin ? 'admin' : 'student',
        'name': name,
        'phone': phone,
        'library_id': finalLibraryId,
        'is_approved': true,
        'student_id': studentId,
      },
    );

    if (response.user != null) {
      final userProfile = UserProfile(
        id: response.user!.id,
        name: name,
        phone: phone,
        email: email,
        role: isAdmin ? 'admin' : 'student',
        feesStatus: 'due',
        isApproved: true, // Admins start as approved, students start as pending (false)
        libraryId: finalLibraryId,
        studentId: studentId,
      );
      
      if (response.session == null) {
        // Email verification required. Session is null, so RLS blocks upsert.
        // Save profile locally to be uploaded upon first successful login.
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pending_user_profile', jsonEncode(userProfile.toJson()));
        
        throw const AuthException('Registration successful! Please check your email to verify your account.', statusCode: 'verification_required');
      } else {
        await _client.from('user_profiles').upsert(userProfile.toJson());
        _currentUser = userProfile;
        
        if (!isAdmin && finalLibraryId != null) {
          await sendNotificationToAdmins(finalLibraryId, 'New student $name registered and is awaiting approval.');
        }
        
        return _currentUser;
      }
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
    if (currentLibId == null || currentLibId.isEmpty) {
      return LibraryConfig.defaultConfig;
    }
    try {
      final data = await _client
          .from('library_configs')
          .select()
          .eq('library_id', currentLibId)
          .maybeSingle();
      if (data == null) {
        final defaultConfig = LibraryConfig.defaultConfig.copyWith(
          libraryId: currentLibId,
        );
        return defaultConfig;
      }
      return LibraryConfig.fromJson(data);
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> saveLibraryConfig(LibraryConfig config) async {
    final currentLibId = _currentUser?.libraryId ?? config.libraryId;
    if (currentLibId == null || currentLibId.isEmpty) {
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
        await _client.from('library_configs').insert(json);
      } else {
        final dbUuid = data['id'] as String;
        json['id'] = dbUuid;
        await _client.from('library_configs').update(json).eq('id', dbUuid);
      }
    } catch (e) {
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
          final key = '${floor.id}_${r}_$c';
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
    final seatData = await _client.from('seats').select('assigned_student_id').eq('id', seatId).single();
    final assignedStudentId = seatData['assigned_student_id'];

    await _client.from('seats').update({
      'assigned_student_id': null,
      'assigned_student_name': null,
      'assigned_student_phone': null,
      if (assignedStudentId == null) 'fees_status': null,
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
    final now = DateTime.now().toUtc().toIso8601String();
    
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
    final now = DateTime.now().toUtc().toIso8601String();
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
      updateData['membership_expiry_date'] = baseDate.add(Duration(days: durationDays)).toUtc().toIso8601String();
    }

    await _client.from('user_profiles').update(updateData).eq('id', studentId);

    // Sync seats table where this student is assigned or checked in
    await _client.from('seats').update({'fees_status': newStatus}).eq('assigned_student_id', studentId);
    await _client.from('seats').update({'fees_status': newStatus}).eq('current_student_id', studentId);
  }

  @override
  Future<void> collectFee(String studentId, String adminUserId, double amountPaid, double monthlyFee, {String? newPlanId, String? newPlanName, DateTime? requestedAt}) async {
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
      'membership_expiry_date': baseDate.add(Duration(days: daysToAdd)).toUtc().toIso8601String(),
    };
    if (newPlanId != null) {
      updateData['subscription_plan_id'] = newPlanId;
      updateData['subscription_plan_name'] = newPlanName;
    }

    await _client.from('user_profiles').update(updateData).eq('id', studentId);
    
    // Sync seats table where this student is assigned or checked in
    await _client.from('seats').update({'fees_status': 'paid'}).eq('assigned_student_id', studentId);
    await _client.from('seats').update({'fees_status': 'paid'}).eq('current_student_id', studentId);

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
        'paid_date': DateTime.now().toUtc().toIso8601String(),
        'collected_by': adminName,
        if (requestedAt != null) 'requested_at': requestedAt.toUtc().toIso8601String(),
      });
      // Fee payment logged successfully
    } catch (paymentErr) {
      // Ignore payment log errors silently — core fee update already succeeded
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
  Future<void> sendNotificationToAdmins(String libraryId, String message) async {
    try {
      await _client.rpc('push_notification_to_admins', params: {
        'p_library_id': libraryId,
        'p_message': message,
      });
    } catch (e) {
      try {
        final admins = await _client.from('user_profiles').select('id, notifications').eq('role', 'admin').eq('library_id', libraryId);
        for (var admin in admins) {
          final currentNotifs = List<String>.from(admin['notifications'] ?? []);
          currentNotifs.insert(0, message);
          await _client.from('user_profiles').update({
            'notifications': currentNotifs,
          }).eq('id', admin['id']);
        }
      } catch (_) {}
    }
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
      'membership_expiry_date': expiryDate.toUtc().toIso8601String(),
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
  Future<Map<String, String>> addOfflineStudent({
    required String name,
    required String phone,
    required String adminLibraryId,
    required DateTime dob,
    required String libraryName,
    String? address,
    String? subscriptionPlanId,
    String? subscriptionPlanName,
    String? seatId,
    double? feeAmountPaid,
  }) async {
    // Generate studentId first so it can be assigned if reactivating
    final studentId = await _generateStudentId(adminLibraryId);
    final random = dart_math.Random();
    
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

    final feesStatus = feeAmountPaid != null ? 'paid' : 'due';

    final dobIso = dob.toIso8601String().split('T').first;

    // Try to check and reactivate if the student was soft-deleted before
    try {
      final existingDeleted = await _client
          .from('user_profiles')
          .select('id, email')
          .eq('phone', phone)
          .eq('library_id', adminLibraryId)
          .eq('is_deleted', true)
          .maybeSingle();

      if (existingDeleted != null) {
        final profileId = existingDeleted['id'] as String;
        final existingEmail = existingDeleted['email'] as String;

        // Reactivate student profile directly
        await _client.from('user_profiles').update({
          'is_deleted': false,
          'student_id': studentId,
          'name': name,
          'dob': dobIso,
          'address': address,
          'fees_status': feesStatus,
          'subscription_plan_id': subscriptionPlanId,
          'subscription_plan_name': subscriptionPlanName,
          'is_approved': true,
          if (expiryDate != null) 'membership_expiry_date': expiryDate.toUtc().toIso8601String(),
        }).eq('id', profileId);

        // Regenerate temporary password for them to log in
        final newPassword = await regeneratePassword(profileId, name);
        
        if (seatId != null) {
          await assignSeat(
            seatId: seatId,
            studentId: profileId,
            studentName: name,
            studentPhone: phone,
            adminUserId: _currentUser?.id ?? '',
          );
        }
        
        if (feeAmountPaid != null) {
          try {
            await _client.from('fee_payments').insert({
              'library_id': adminLibraryId,
              'student_id': profileId,
              'student_name': name,
              'amount': feeAmountPaid,
              'plan_name': subscriptionPlanName ?? 'Initial Subscription',
              'paid_date': DateTime.now().toUtc().toIso8601String(),
              'collected_by': _currentUser?.name ?? 'Admin',
            });
          } catch (_) {
            // Ignore fee_payment log errors
          }
        }
        
        return {
          'email': existingEmail,
          'password': newPassword,
        };
      }
    } catch (e) {
      debugPrint('Error checking reactivation: $e. Proceeding to normal student creation.');
    }

    // Generate a unique email using the student ID digits
    final safeName = name.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    final safeLib = libraryName.replaceAll(RegExp(r'[^a-z0-9]', caseSensitive: false), '').toLowerCase();
    final idDigits = studentId.replaceAll(RegExp(r'[^0-9]'), '');
    final generatedEmail = '$safeName$idDigits@$safeLib.com';

    // Generate Password
    final dobYear = DateFormat('yyyy').format(dob);
    final passRandom = random.nextInt(1000).toString().padLeft(3, '0');
    final firstName = name.split(' ').first.toLowerCase();
    final generatedPassword = '$firstName$dobYear$passRandom';

    final joinedDate = DateTime.now().toUtc().toIso8601String();

    // Backup the admin session to restore it later
    final adminSession = _client.auth.currentSession;
    final adminSessionJson = adminSession != null ? jsonEncode(adminSession.toJson()) : null;

    // Create a separate client for signup so admin session is preserved
    final tempClient = SupabaseClient(
      dotenv.env['SUPABASE_URL'] ?? '',
      dotenv.env['SUPABASE_ANON_KEY'] ?? '',
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );

    // Step 1: Create the auth user
    final authResponse = await tempClient.auth.signUp(
      email: generatedEmail,
      password: generatedPassword,
    );

    if (authResponse.user == null) {
      await tempClient.dispose();
      throw const AuthException('Failed to create auth user for student');
    }

    final offlineId = authResponse.user!.id;

    final profileData = {
      'id': offlineId,
      'name': name,
      'phone': phone,
      'email': generatedEmail,
      'role': 'student',
      'library_id': adminLibraryId,
      'is_approved': true,
      'fees_status': feesStatus,
      'address': address,
      'joined_date': joinedDate,
      'student_id': studentId,
      'subscription_plan_id': subscriptionPlanId,
      'subscription_plan_name': subscriptionPlanName,
      'requires_password_reset': true,
      'dob': dobIso,
      if (expiryDate != null) 'membership_expiry_date': expiryDate.toUtc().toIso8601String(),
    };

    // Step 2: Write the profile using tempClient while it has the student's session.
    // Mirrors exactly how register() works — auth.uid() = id passes because
    // tempClient is authenticated as the new student.
    // upsert handles both: no-trigger (INSERT) and trigger-created stub (UPDATE).
    await tempClient.from('user_profiles').upsert(profileData);

    // Step 3: Dispose and re-persist admin session.
    // tempClient.signUp writes to shared browser localStorage, which overwrote
    // the admin's session. We restore the admin session from our JSON backup.
    await tempClient.dispose();
    if (adminSessionJson != null) {
      try {
        await _client.auth.recoverSession(adminSessionJson);
      } catch (_) {
        // Non-fatal fallback
      }
    }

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
          'paid_date': DateTime.now().toUtc().toIso8601String(),
          'collected_by': _currentUser?.name ?? 'Admin',
        });
      } catch (e) {
        // Ignore fee_payment log errors — student was created successfully
      }
    }

    return {
      'email': generatedEmail,
      'password': generatedPassword,
    };
  }

  @override
  Future<String> regeneratePassword(String studentId, String studentName) async {
    final random = dart_math.Random();
    final passRandom = random.nextInt(10000).toString().padLeft(4, '0');
    final firstName = studentName.split(' ').first.toLowerCase();
    final newPassword = '$firstName$passRandom';

    await _client.rpc(
      'admin_reset_password',
      params: {
        'target_user_id': studentId,
        'new_password': newPassword,
      },
    );

    return newPassword;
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
          (data) => data
              .map((e) => UserProfile.fromJson(e))
              .where((u) => !(u.isDeleted))
              .toList(),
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

    // 3. Mark the profile as deleted and set student_id to null in user_profiles table
    await _client.from('user_profiles').update({
      'is_deleted': true,
      'student_id': null,
    }).eq('id', studentId);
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
          return <FeePayment>[];
        });
  }
  @override
  Future<void> submitPaymentRequest(String studentId, String studentName, String? planId, String? planName, double amount, dynamic imageFile, String fileName) async {
    final profileData = await _client.from('user_profiles').select('library_id').eq('id', studentId).single();
    final libraryId = profileData['library_id'];

    final fileExt = fileName.split('.').last;
    final filePath = '$libraryId/$studentId/${DateTime.now().millisecondsSinceEpoch}.$fileExt';
    
    await _client.storage.from('payment_screenshots').uploadBinary(filePath, imageFile);
    final screenshotUrl = _client.storage.from('payment_screenshots').getPublicUrl(filePath);

    await _client.from('payment_requests').insert({
      'library_id': libraryId,
      'student_id': studentId,
      'student_name': studentName,
      'plan_id': planId,
      'plan_name': planName,
      'amount': amount,
      'screenshot_url': screenshotUrl,
      'status': 'pending',
    });

    await sendNotificationToAdmins(libraryId, 'New payment request submitted by $studentName for ₹${amount.toStringAsFixed(0)}');
  }

  @override
  Stream<List<PaymentRequest>> watchPaymentRequests() {
    return _client
        .from('payment_requests')
        .stream(primaryKey: ['id'])
        .map((data) => data.map((e) => PaymentRequest.fromJson(e)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
        .handleError((err) {
          return <PaymentRequest>[];
        });
  }

  @override
  Future<void> approvePaymentRequest(PaymentRequest req, String adminUserId, double baseMonthlyPrice) async {
    await collectFee(
      req.studentId,
      adminUserId,
      req.amount,
      baseMonthlyPrice,
      newPlanId: req.planId,
      newPlanName: req.planName,
      requestedAt: req.createdAt,
    );

    await _client.from('payment_requests').update({
      'status': 'approved',
    }).eq('id', req.id);

    await sendNotification(req.studentId, 'Your payment request for ${req.planName ?? 'a plan'} of ₹${req.amount.toStringAsFixed(0)} was approved.');
  }

  @override
  Future<void> rejectPaymentRequest(PaymentRequest req) async {
    await _client.from('payment_requests').update({
      'status': 'rejected',
    }).eq('id', req.id);

    await sendNotification(req.studentId, 'Your payment request for ${req.planName ?? 'a plan'} of ₹${req.amount.toStringAsFixed(0)} was rejected.');
  }
}
