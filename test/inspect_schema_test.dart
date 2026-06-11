import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('inspect database schema', () async {
    print('Initializing SupabaseClient directly...');
    final client = SupabaseClient(
      'https://oolevexeyzicwnyrgiqc.supabase.co',
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9vbGV2ZXhleXppY3dueXJnaXFjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEwMTUzODksImV4cCI6MjA5NjU5MTM4OX0.oWE-UDcqaX6AZOT0-WehDgrXuiibjprONXpY6jbSThg',
    );
    
    try {
      print('Fetching user_profiles schema...');
      final data = await client.from('user_profiles').select().limit(1);
      if (data.isNotEmpty) {
        print('Columns in user_profiles: ${data.first.keys.toList()}');
        print('Row data: ${data.first}');
      } else {
        print('user_profiles table is empty.');
      }
    } catch (e) {
      print('Error fetching user_profiles: $e');
    }

    try {
      print('Fetching seats schema...');
      final data = await client.from('seats').select().limit(1);
      if (data.isNotEmpty) {
        print('Columns in seats: ${data.first.keys.toList()}');
        print('Seat row data: ${data.first}');
      }
    } catch (e) {
      print('Error fetching seats: $e');
    }
  });
}
