import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  print('Initializing Supabase...');
  await Supabase.initialize(
    url: 'https://oolevexeyzicwnyrgiqc.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9vbGV2ZXhleXppY3dueXJnaXFjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEwMTUzODksImV4cCI6MjA5NjU5MTM4OX0.oWE-UDcqaX6AZOT0-WehDgrXuiibjprONXpY6jbSThg',
  );
  
  final client = Supabase.instance.client;
  try {
    print('Fetching library_configs columns...');
    final data = await client.from('library_configs').select().limit(1);
    if (data.isNotEmpty) {
      print('Columns in library_configs: ${data.first.keys.toList()}');
      print('Row data: ${data.first}');
    } else {
      print('library_configs table is empty. Attempting to get columns via a dummy query...');
      // Let's insert a dummy row and rollback or catch error to inspect column structure if needed
    }
  } catch (e) {
    print('Error fetching library_configs: $e');
  }
}
