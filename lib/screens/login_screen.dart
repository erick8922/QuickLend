import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/session.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'borrower_home_screen.dart';
import 'dashboard_screen.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  bool loading = false;

  Future<void> login() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);

    try {
      final auth = Supabase.instance.client.auth;
      await auth.signInWithPassword(
        email: email.text.trim(),
        password: password.text,
      );

      await clearRole();
      final role = await loadRole(refresh: true);
      if (!mounted) return;

      if (role == null) {
        await auth.signOut(scope: SignOutScope.local);
        if (mounted) {
          showMessage(context, 'Could not load your account. Please try again.');
        }
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => role == 'borrower'
              ? const BorrowerHomeScreen()
              : const DashboardScreen(),
        ),
      );
    } on AuthException {
      if (mounted) showMessage(context, 'Wrong email or password.');
    } catch (_) {
      if (mounted) {
        showMessage(context,
            'No internet. Connect to the internet to log in the first time.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              dark ? const Color(0xFF123524) : const Color(0xFFD3F3DE),
              scheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Form(
                  key: formKey,
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(24),
                    children: [
                      const BrandLogo(height: 150),
                      const SizedBox(height: 8),
                      Text(
                        businessName.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tagline,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 18, fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: deco('Email', icon: Icons.email),
                        validator: (v) => v!.contains('@') && v.contains('.')
                            ? null
                            : 'Please enter a valid email',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: password,
                        obscureText: hidden,
                        decoration:
                            deco('Password', icon: Icons.lock).copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(hidden
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () => setState(() => hidden = !hidden),
                          ),
                        ),
                        validator: (v) =>
                            v!.isEmpty ? 'Please enter your password' : null,
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: loading ? null : login,
                        child: loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))
                            : const Text('Log In'),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignUpScreen()),
                        ),
                        child: const Text(
                            'New borrower? Create your account'),
                      ),
                    ],
                  ),
                ),
              ),
              const Positioned(top: 4, right: 4, child: ThemeButton()),
            ],
          ),
        ),
      ),
    );
  }
}