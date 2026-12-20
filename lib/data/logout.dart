import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../screens/login_screen.dart';
import '../widgets/common.dart';
import 'business.dart';
import 'database.dart';
import 'session.dart';
import 'sync.dart';

Future<void> logoutLender(BuildContext context) async {
  final yes = await confirm(
      context, 'Log out?', 'You will need to log in again.', 'Log Out');
  if (!yes || !context.mounted) return;

  // Upload everything first so nothing is lost
  await SyncService.instance.sync();
  final waiting = await SyncService.instance.watchPending().first;
  if (!context.mounted) return;

  if (waiting > 0) {
    final sure = await confirm(
        context,
        'Not uploaded yet',
        '$waiting change(s) are not in the cloud yet. If you log out now, '
            'they will be lost. Connect to the internet and try again, '
            'or log out anyway.',
        'Log out anyway');
    if (!sure || !context.mounted) return;
  }

  await db.wipeAll();
  await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
  await clearRole();
  await clearBusinessName();
  if (!context.mounted) return;

  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}