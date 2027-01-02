import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/session.dart';
import '../widgets/common.dart';
import 'borrower_home_screen.dart';
import 'dashboard_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailForm = GlobalKey<FormState>();
  final resetForm = GlobalKey<FormState>();
  final email = TextEditingController();
  final code = TextEditingController();
  final password = TextEditingController();
  bool codeSent = false;
  bool verified = false;
  bool hidden = true;
  bool loading = false;

  Future<void> sendCode() async {
    if (!codeSent && !emailForm.currentState!.validate()) return;
    setState(() => loading = true);
    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(email.text.trim());
      if (!mounted) return;
      setState(() {
        codeSent = true;
        verified = false;
      });
      showMessage(context, 'If this email has an account, we sent a code.');
    } on AuthException catch (e) {
      if (mounted) {
        showMessage(
            context,
            e.message.toLowerCase().contains('rate')
                ? 'Too many tries. Please wait a few minutes.'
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

  Future<void> resetPassword() async {
    if (!resetForm.currentState!.validate()) return;
    setState(() => loading = true);
    final auth = Supabase.instance.client.auth;
    try {
      if (!verified) {
        await auth.verifyOTP(
          email: email.text.trim(),
          token: code.text.trim(),
          type: OtpType.recovery,
        );
        verified = true;
      }
      await auth.updateUser(UserAttributes(password: password.text));

      await clearRole();
      final role = await loadRole(refresh: true);
      if (!mounted) return;

      if (role == null) {
        await auth.signOut(scope: SignOutScope.local);
        if (mounted) {
          showMessage(context,
              'Password changed. Please log in with your new password.');
          Navigator.pop(context);
        }
        return;
      }

      showMessage(context, 'Password changed');
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => role == 'borrower'
              ? const BorrowerHomeScreen()
              : const DashboardScreen(),
        ),
        (_) => false,
      );
    } on AuthException catch (e) {
      if (mounted) {
        showMessage(context,
            verified ? e.message : 'The code is wrong or already expired.');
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
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!codeSent)
            Form(
              key: emailForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Enter your email. We will send you a code.'),
                  gap,
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: deco('Email', icon: Icons.email),
                    validator: (v) => v!.contains('@') && v.contains('.')
                        ? null
                        : 'Please enter a valid email',
                  ),
                  gap,
                  FilledButton(
                    onPressed: loading ? null : sendCode,
                    child: loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Send Code'),
                  ),
                ],
              ),
            )
          else
            Form(
              key: resetForm,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('We sent a code to ${email.text.trim()}. '
                      'Check your inbox and spam folder.'),
                  gap,
                  TextFormField(
                    controller: code,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    decoration: deco('Code from email', hint: '6 digits'),
                    validator: (v) => v!.trim().length < 6
                        ? 'Enter the code from your email'
                        : null,
                  ),
                  gap,
                  TextFormField(
                    controller: password,
                    obscureText: hidden,
                    decoration:
                        deco('New password', hint: 'At least 8 characters')
                            .copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(
                            hidden ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hidden = !hidden),
                      ),
                    ),
                    validator: (v) =>
                        v!.length < 8 ? 'Use at least 8 characters' : null,
                  ),
                  gap,
                  FilledButton(
                    onPressed: loading ? null : resetPassword,
                    child: loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Change Password'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: loading ? null : sendCode,
                    child: const Text('Send a new code'),
                  ),
                  TextButton(
                    onPressed: loading
                        ? null
                        : () => setState(() {
                              codeSent = false;
                              verified = false;
                              code.clear();
                            }),
                    child: const Text('Use a different email'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}