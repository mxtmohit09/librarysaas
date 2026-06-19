import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('check if fee_payments table exists', () async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://oolevexeyzicwnyrgiqc.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9vbGV2ZXhleXppY3dueXJnaXFjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEwMTUzODksImV4cCI6MjA5NjU5MTM4OX0.oWE-UDcqaX6AZOT0-WehDgrXuiibjprONXpY6jbSThg',
    );
    final client = Supabase.instance.client;
    try {
      print('Querying fee_payments table...');
      final data = await client.from('fee_payments').select().limit(1);
      print('Success! Table exists. Data length: ${data.length}');
    } catch (e) {
      print('Error querying fee_payments: $e');
    }
  });
}
