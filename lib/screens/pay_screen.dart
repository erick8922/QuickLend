import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../data/borrower_api.dart';
import '../data/database.dart' show peso;
import '../widgets/common.dart';

class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.loan, required this.lender});
  final MyLoan loan;
  final Map<String, dynamic>? lender;

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  final formKey = GlobalKey<FormState>();
  final amount = TextEditingController();
  final reference = TextEditingController();
  String method = 'Cash';
  XFile? proof;
  bool loading = false;

  String get gcashNumber =>
      (widget.lender?['gcash_number'] as String?) ?? '';
  String get gcashName => (widget.lender?['gcash_name'] as String?) ?? '';
  bool get gcashReady => gcashNumber.isNotEmpty;

  Future<void> pickProof() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1280,
    );
    if (file != null) setState(() => proof = file);
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    if (method == 'GCash' && !gcashReady) {
      showMessage(context, 'Your lender has not added a GCash number yet.');
      return;
    }
    if (method == 'GCash' && proof == null) {
      showMessage(context, 'Please attach your GCash screenshot.');
      return;
    }

    final value = toCentavos(amount.text);
    final yes = await confirm(
        context,
        'Send this payment?',
        'Amount: ${peso(value)}\nPaid by: $method\n'
            'Your lender will check it first.',
        'Send');
    if (!yes) return;

    setState(() => loading = true);
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser!.id;
    final id = const Uuid().v4();
    String? path;

    try {
      if (method == 'GCash') {
        final png = proof!.path.toLowerCase().endsWith('.png');
        path = '$userId/$id.${png ? 'png' : 'jpg'}';
        await client.storage.from('payment-proofs').uploadBinary(
              path,
              await proof!.readAsBytes(),
              fileOptions:
                  FileOptions(contentType: png ? 'image/png' : 'image/jpeg'),
            );
      }

      await client.from('payments').insert({
        'id': id,
        'loan_id': widget.loan.id,
        'amount': value,
        'method': method,
        'status': 'Pending',
        'reference': method == 'GCash' ? reference.text : null,
        'proof_path': path,
        'submitted_by': userId,
      });

      if (!mounted) return;
      showMessage(
          context, 'Payment sent. Waiting for your lender to confirm.');
      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (path != null) {
        try {
          await client.storage.from('payment-proofs').remove([path]);
        } catch (_) {}
      }
      if (!mounted) return;
      showMessage(
          context,
          e.code == '23505'
              ? 'This GCash reference number was already used.'
              : e.message.contains('remaining balance')
                  ? 'That is more than your remaining balance.'
                  : 'Could not send the payment. Please try again.');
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
    amount.dispose();
    reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final loan = widget.loan;

    return Scaffold(
      appBar: AppBar(title: const Text('Make a Payment')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Balance: ${peso(loan.balance)}',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            gap,
            TextFormField(
              controller: amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [moneyInput],
              decoration:
                  deco('Amount', hint: 'Up to ${peso(loan.balance)}'),
              validator: (v) {
                final value = toCentavos(v!);
                if (value <= 0) return 'Enter an amount';
                if (value > loan.balance) return 'More than your balance';
                return null;
              },
            ),
            TextButton(
              onPressed: () =>
                  amount.text = (loan.balance / 100).toStringAsFixed(2),
              child: const Text('Pay full balance'),
            ),
            DropdownButtonFormField<String>(
              initialValue: method,
              decoration: deco('How did you pay?'),
              items: const [
                DropdownMenuItem(
                    value: 'Cash', child: Text('Cash (I gave it to my lender)')),
                DropdownMenuItem(
                    value: 'GCash', child: Text('GCash (I sent it)')),
              ],
              onChanged: (v) => setState(() => method = v!),
            ),
            gap,
            if (method == 'Cash')
              const Text('Your lender must confirm that they received the cash.'),
            if (method == 'GCash') ...[
              if (!gcashReady)
                const Text('Your lender has not added a GCash number yet.')
              else
                Card(
                  child: ListTile(
                    title: Text('Send to: $gcashNumber'),
                    subtitle: Text(gcashName),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: gcashNumber));
                        if (context.mounted) {
                          showMessage(context, 'Number copied');
                        }
                      },
                    ),
                  ),
                ),
              gap,
              TextFormField(
                controller: reference,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(13),
                ],
                decoration:
                    deco('GCash reference number', hint: '13 digits'),
                validator: (v) => method == 'GCash' && v!.length != 13
                    ? 'Enter the 13-digit reference number'
                    : null,
              ),
              gap,
              OutlinedButton.icon(
                onPressed: pickProof,
                icon: const Icon(Icons.image),
                label: Text(proof == null
                    ? 'Attach GCash screenshot'
                    : 'Screenshot attached (tap to change)'),
              ),
            ],
            gap,
            FilledButton(
              onPressed: loading ? null : submit,
              child: loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Send Payment'),
            ),
          ],
        ),
      ),
    );
  }
}