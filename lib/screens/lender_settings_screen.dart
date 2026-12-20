import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/business.dart';
import '../widgets/common.dart';

class LenderSettingsScreen extends StatefulWidget {
  const LenderSettingsScreen({super.key});

  @override
  State<LenderSettingsScreen> createState() => _LenderSettingsScreenState();
}

class _LenderSettingsScreenState extends State<LenderSettingsScreen> {
  final formKey = GlobalKey<FormState>();
  final business = TextEditingController();
  final number = TextEditingController();
  final accountName = TextEditingController();
  String? lenderId;
  bool loading = true;
  bool saving = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final row = await Supabase.instance.client
          .from('lenders')
          .select()
          .maybeSingle()
          .timeout(const Duration(seconds: 10));
      if (row == null) throw StateError('No lender row');
      lenderId = row['id'] as String;
      business.text = (row['business_name'] as String?) ?? '';
      number.text = (row['gcash_number'] as String?) ?? '';
      accountName.text = (row['gcash_name'] as String?) ?? '';
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      await Supabase.instance.client.from('lenders').update({
        'business_name': business.text.trim(),
        'gcash_number': number.text.isEmpty ? null : number.text,
        'gcash_name':
            accountName.text.trim().isEmpty ? null : accountName.text.trim(),
      }).eq('id', lenderId!);
      await saveBusinessName(business.text);
      if (!mounted) return;
      showMessage(context, 'Saved');
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not save. Check your internet.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    business.dispose();
    number.dispose();
    accountName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Business and GCash Details')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Cannot load. Please check your internet.'),
                      const SizedBox(height: 12),
                      FilledButton(
                          onPressed: load, child: const Text('Try again')),
                    ],
                  ),
                )
              : Form(
                  key: formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                          'Your business name is shown in the app. '
                          'Your borrowers see your GCash details when they pay.'),
                      gap,
                      TextFormField(
                        controller: business,
                        textCapitalization: TextCapitalization.words,
                        decoration: deco('Business name',
                            hint: 'Example: Maming Walk-In Seller'),
                        validator: (v) => v!.trim().isEmpty
                            ? 'Please enter your business name'
                            : null,
                      ),
                      gap,
                      TextFormField(
                        controller: number,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        decoration: deco('GCash number',
                            hint: '11 digits, starts with 09'),
                        validator: (v) => v!.isEmpty ||
                                RegExp(r'^09\d{9}$').hasMatch(v)
                            ? null
                            : 'Enter a valid number like 09171234567',
                      ),
                      gap,
                      TextFormField(
                        controller: accountName,
                        textCapitalization: TextCapitalization.words,
                        decoration: deco('Name on the GCash account'),
                        validator: (v) =>
                            number.text.isNotEmpty && v!.trim().isEmpty
                                ? 'Please enter the account name'
                                : null,
                      ),
                      gap,
                      FilledButton(
                        onPressed: saving ? null : save,
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ),
    );
  }
}