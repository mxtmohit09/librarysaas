import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/supabase_library_repository.dart';
import '../providers/providers.dart';

Future<void> debugCheckIn(WidgetRef ref, String seatId, String studentId, String studentName, String studentPhone, String shift, String adminId) async {
  final repo = ref.read(libraryRepositoryProvider) as SupabaseLibraryRepository;
  final client = repo.client;
  final now = DateTime.now().toIso8601String();

  print('--- Debug Check-In Started ---');
  
  try {
    print('1. Querying fees_status from user_profiles...');
    final user = await client.from('user_profiles').select('fees_status').eq('id', studentId).single();
    print('   -> Success! fees_status: ${user['fees_status']}');
    final feesStatus = user['fees_status'] as String? ?? 'due';

    print('2. Updating seats table...');
    await client.from('seats').update({
      'current_student_id': studentId,
      'current_student_name': studentName,
      'current_student_phone': studentPhone,
      'check_in_time': now,
      'shift': shift,
      'fees_status': feesStatus,
    }).eq('id', seatId);
    print('   -> Success!');

    print('3. Querying admin name...');
    String checkedInByName = 'Self';
    if (adminId != studentId) {
       final adminData = await client.from('user_profiles').select('name').eq('id', adminId).single();
       checkedInByName = adminData['name'] ?? 'Admin';
    }
    print('   -> Success! checkedInByName: $checkedInByName');

    print('4. Querying seat_label from seats...');
    final seatData = await client.from('seats').select('seat_label').eq('id', seatId).single();
    print('   -> Success! seat_label: ${seatData['seat_label']}');

    print('5. Inserting into check_in_logs...');
    await client.from('check_in_logs').insert({
      'seat_id': seatId,
      'seat_label': seatData['seat_label'],
      'student_id': studentId,
      'student_name': studentName,
      'student_phone': studentPhone,
      'check_in_time': now,
      'checked_in_by_name': checkedInByName,
      'action': 'check_in',
    });
    print('   -> Success!');

    print('--- Debug Check-In Finished Successfully ---');
  } catch (e) {
    print('!!! FAILED at the last step !!!');
    print('Error Details: $e');
    throw e;
  }
}
