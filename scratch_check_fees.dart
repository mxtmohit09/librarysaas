import 'package:supabase/supabase.dart';
import 'lib/core/constants/supabase_constants.dart';

void main() async {
  final client = SupabaseClient(SupabaseConstants.supabaseUrl, SupabaseConstants.supabaseAnonKey);
  
  try {
    final res = await client.from('fee_payments').select('*');
    print('Fee Payments: $res');
    
    final students = await client.from('user_profiles').select('id, name, fees_status, subscription_plan_name').eq('role', 'student');
    print('Students: $students');
  } catch (e) {
    print('Error: $e');
  }
}
