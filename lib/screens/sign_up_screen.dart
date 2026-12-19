import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/session.dart';
import '../widgets/common.dart';
import 'borrower_home_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final formKey = GlobalKey<FormState>();
  final code = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  bool loading = false;

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);
    final auth = Supabase.instance.client.auth;

    try {
      try {
        final res = await auth.signUp(
          email: email.text.trim(),
          password: password.text,
        );
        if (res.session == null) {
          if (mounted) {
            showMessage(context,
                'Check your email to confirm your account, then log in.');
          }
          return;
        }
      } on AuthException catch (e) {
        // Account exists already (for example, a wrong code was typed before)
        if (!e.message.toLowerCase().contains('already')) rethrow;
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }

      await Supabase.instance.client
          .rpc('claim_borrower', params: {'p_code': code.text.trim()});

      await clearRole();
      await loadRole(refresh: true);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const BorrowerHomeScreen()),
        (_) => false,
      );
    } on PostgrestException catch (e) {
      await auth.signOut(scope: SignOutScope.local);
      if (mounted) {
        showMessage(
            context,
            e.message.contains('Invalid')
                ? 'That invite code is not valid or was already used.'
                : 'Something went wrong. Please try again.');
      }
    } on AuthException catch (e) {
      if (mounted) showMessage(context, e.message);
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
    code.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Create Borrower Account')),
      body: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Ask your lender for your invite code. '
                'Your name is already saved by your lender.'),
            gap,
            TextFormField(
              controller: code,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: deco('Invite code', hint: '10 letters and numbers'),
              validator: (v) =>
                  v!.trim().length != 10 ? 'The code has 10 characters' : null,
            ),
            gap,
            TextFormField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: deco('Email'),
              validator: (v) => v!.contains('@') && v.contains('.')
                  ? null
                  : 'Please enter a valid email',
            ),
            gap,
            TextFormField(
              controller: password,
              obscureText: hidden,
              decoration: deco('Password', hint: 'At least 8 characters')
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
            FilledButton(
              onPressed: loading ? null : submit,
              child: loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Create Account'),
            ),
          ],
        ),
      ),
    );
  }
}