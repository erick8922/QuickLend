import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/common.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final formKey = GlobalKey<FormState>();
  final current = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  bool hidden = true;
  bool loading = false;

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);
    final auth = Supabase.instance.client.auth;

    try {
      final mail = auth.currentUser?.email;
      if (mail == null) {
        showMessage(context, 'Please log in again.');
        return;
      }
      // Checks that the current password is correct
      await auth.signInWithPassword(email: mail, password: current.text);
      await auth.updateUser(UserAttributes(password: newPassword.text));
      if (!mounted) return;
      showMessage(context, 'Password changed');
      Navigator.pop(context);
    } on AuthException catch (e) {
      if (mounted) {
        showMessage(
            context,
            e.message.toLowerCase().contains('invalid')
                ? 'Your current password is wrong.'
                : e.message);
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'No internet. Please connect and try again.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    current.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Widget passwordField(TextEditingController c, String label,
      {String? Function(String?)? validator}) {
    return TextFormField(
      controller: c,
      obscureText: hidden,
      decoration: deco(label).copyWith(
        suffixIcon: IconButton(
          icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => hidden = !hidden),
        ),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Change Password')),
      body: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            passwordField(current, 'Current password',
                validator: (v) =>
                    v!.isEmpty ? 'Enter your current password' : null),
            gap,
            passwordField(newPassword, 'New password',
                validator: (v) =>
                    v!.length < 8 ? 'Use at least 8 characters' : null),
            gap,
            passwordField(confirmPassword, 'Confirm new password',
                validator: (v) =>
                    v != newPassword.text ? 'Passwords do not match' : null),
            gap,
            FilledButton(
              onPressed: loading ? null : save,
              child: loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save New Password'),
            ),
          ],
        ),
      ),
    );
  }
}