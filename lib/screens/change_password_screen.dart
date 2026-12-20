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
  final password = TextEditingController();
  final again = TextEditingController();
  bool hidden = true;
  bool loading = false;

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);

    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(password: password.text));
      if (!mounted) return;
      showMessage(context, 'Password changed');
      Navigator.pop(context);
    } on AuthException catch (e) {
      if (mounted) {
        showMessage(
            context,
            e.message.toLowerCase().contains('different')
                ? 'Please choose a password you have not used before.'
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
    password.dispose();
    again.dispose();
    super.dispose();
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
            TextFormField(
              controller: password,
              obscureText: hidden,
              decoration: deco('New password', hint: 'At least 8 characters')
                  .copyWith(
                suffixIcon: IconButton(
                  icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => hidden = !hidden),
                ),
              ),
              validator: (v) =>
                  v!.length < 8 ? 'Use at least 8 characters' : null,
            ),
            gap,
            TextFormField(
              controller: again,
              obscureText: hidden,
              decoration: deco('Type the new password again'),
              validator: (v) =>
                  v != password.text ? 'The passwords do not match' : null,
            ),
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