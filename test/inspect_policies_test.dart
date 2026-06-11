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
      print('Fetching RLS policies...');
      final data = await client.rpc('get_policies');
      print(data);
    } catch (e) {
      print('Error fetching policies via rpc: $e');
    }
  });
}
