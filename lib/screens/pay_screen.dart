import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../data/borrower_api.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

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

  @override
  void initState() {
    super.initState();
    final next = widget.loan.nextAmount;
    if (next > 0) amount.text = (next / 100).toStringAsFixed(2);
  }

  void setAmount(int centavos) =>
      setState(() => amount.text = (centavos / 100).toStringAsFixed(2));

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
        'Amount: ${money(value)}\nPaid by: $method\n'
            'Your lender will check it first.',
        'Send');
    if (!yes || !mounted) return;

    setState(() => loading = true);
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser!.id;
    final id = const Uuid().v4();
    final ref =
        method == 'GCash' ? reference.text.trim().toUpperCase() : null;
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
        'reference': ref,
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
    final next = loan.nextAmount;

    return Scaffold(
      appBar: AppBar(title: const Text('Make a Payment')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Balance'),
                          Text(money(loan.balance),
                              style: const TextStyle(
                                  fontSize: 26, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    Text(loan.type == 'Item'
                        ? 'Item: ${loan.itemName ?? ''}'
                        : '${loan.type} loan'),
                  ],
                ),
              ),
            ),
            gap,
            TextFormField(
              controller: amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [moneyInput],
              decoration:
                  deco('Amount', hint: 'Up to ${money(loan.balance)}'),
              validator: (v) {
                final value = toCentavos(v!);
                if (value <= 0) return 'Enter an amount';
                if (value > loan.balance) return 'More than your balance';
                return null;
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (next > 0 && next < loan.balance)
                  ActionChip(
                    label: Text('Next payment ${money(next)}'),
                    onPressed: () => setAmount(next),
                  ),
                ActionChip(
                  label: Text('Full balance ${money(loan.balance)}'),
                  onPressed: () => setAmount(loan.balance),
                ),
              ],
            ),
            gap,
            const Text('How did you pay?',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: 'Cash',
                    icon: Icon(Icons.payments_outlined),
                    label: Text('Cash')),
                ButtonSegment(
                    value: 'GCash',
                    icon: Icon(Icons.phone_android),
                    label: Text('GCash')),
              ],
              selected: {method},
              onSelectionChanged: (s) => setState(() => method = s.first),
            ),
            gap,
            if (method == 'Cash')
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text(
                      'Give the cash to your lender. They must confirm that they received it.'),
                ),
              ),
            if (method == 'GCash') ...[
              if (!gcashReady)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Your lender has not added a GCash number yet.'),
                  ),
                )
              else
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.phone_android),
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
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                decoration: deco('GCash reference number',
                    hint: 'Copy it exactly from your GCash receipt'),
                validator: (v) => method == 'GCash' && v!.trim().isEmpty
                    ? 'Enter the reference number'
                    : null,
              ),
              gap,
              OutlinedButton.icon(
                onPressed: pickProof,
                icon: const Icon(Icons.image),
                label: Text(proof == null
                    ? 'Attach GCash screenshot'
                    : 'Change screenshot'),
              ),
              if (proof != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(proof!.path),
                      height: 180, fit: BoxFit.cover),
                ),
              ],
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