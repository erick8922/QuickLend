import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Returns 'lender' or 'borrower'. The role is saved on the phone,
// so the lender can still open the app without internet.
Future<String?> loadRole({bool refresh = false}) async {
  final prefs = await SharedPreferences.getInstance();
  final cached = prefs.getString('role');
  if (cached != null && !refresh) return cached;

  try {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return cached;

    final row = await Supabase.instance.client
        .from('profiles')
        .select('role')
        .eq('id', uid)
        .maybeSingle()
        .timeout(const Duration(seconds: 8));
    final role = row?['role'] as String?;
    if (role != null) await prefs.setString('role', role);
    return role ?? cached;
  } catch (_) {
    return cached;
  }
}

Future<void> clearRole() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('role');
}