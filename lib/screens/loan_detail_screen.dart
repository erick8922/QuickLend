import 'package:drift/drift.dart' show Value, BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database.dart';
import '../widgets/common.dart';
import 'new_loan_screen.dart';

class LoanDetailScreen extends StatefulWidget {
  final String loanId;
  const LoanDetailScreen({super.key, required this.loanId});

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  final formKey = GlobalKey<FormState>();
  final amount = TextEditingController();
  final reference = TextEditingController();
  late final loans = db.watchLoans();
  String method = 'Cash';

  Future<void> pay(LoanInfo info) async {
    if (!formKey.currentState!.validate()) return;
    final value = toCentavos(amount.text);
    final ref =
        method == 'GCash' ? reference.text.trim().toUpperCase() : null;

    if (ref != null) {
      final used = await (db.select(db.payments)
            ..where((p) => p.reference.equals(ref) & p.deletedAt.isNull()))
          .get();
      if (!mounted) return;
      if (used.isNotEmpty) {
        showMessage(context, 'This GCash reference number was already used.');
        return;
      }
    }

    final yes = await confirm(
        context,
        'Save this payment?',
        '${info.borrower.name}\nPayment: ${peso(value)} ($method)\n'
            'New balance: ${peso(info.balance - value)}',
        'Save');
    if (!yes) return;

    await db.into(db.payments).insert(PaymentsCompanion.insert(
          loanId: info.loan.id,
          amount: value,
          method: method,
          reference: Value(ref),
        ));
    amount.clear();
    reference.clear();
    if (mounted) showMessage(context, 'Payment saved');
  }

  Future<void> remove(Payment p) async {
    if (await confirm(context, 'Delete payment?',
        '${peso(p.amount)} will be added back to the balance.', 'Delete')) {
      await db.softDeletePayment(p.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Loan Details')),
      body: StreamBuilder<List<LoanInfo>>(
        stream: loans,
        builder: (context, snapshot) {
          final found = (snapshot.data ?? [])
              .where((i) => i.loan.id == widget.loanId);
          if (found.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          final info = found.first;
          final loan = info.loan;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(info.borrower.name, style: const TextStyle(fontSize: 22)),
              Text('${loan.type} ${loan.itemName ?? ''}\n'
                  'Status: ${info.status}\n'
                  'Released: ${formatDate(loan.dateReleased)}\n'
                  'Due: ${formatDate(loan.dueDate)}\n'
                  'Total: ${peso(loan.total)}\n'
                  'Paid: ${peso(info.paid)}'),
              Text('Balance: ${peso(info.balance)}',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
              gap,
              if (info.balance > 0) ...[
                Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: amount,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [moneyInput],
                        decoration: deco('Payment amount',
                            hint: 'Up to ${peso(info.balance)}'),
                        validator: (v) {
                          final value = toCentavos(v!);
                          if (value <= 0) return 'Enter an amount';
                          if (value > info.balance) {
                            return 'More than the balance';
                          }
                          return null;
                        },
                      ),
                      TextButton(
                        onPressed: () => amount.text =
                            (info.balance / 100).toStringAsFixed(2),
                        child: const Text('Pay full balance'),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: method,
                        decoration: deco('Paid by'),
                        items: const [
                          DropdownMenuItem(
                              value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(
                              value: 'GCash', child: Text('GCash')),
                        ],
                        onChanged: (v) => setState(() => method = v!),
                      ),
                      gap,
                      if (method == 'GCash') ...[
                        TextFormField(
                          controller: reference,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(40)
                          ],
                          decoration: deco('GCash reference number',
                              hint: 'Copy it exactly from the GCash receipt'),
                          validator: (v) => v!.trim().isEmpty
                              ? 'Enter the reference number'
                              : null,
                        ),
                        gap,
                      ],
                      FilledButton(
                          onPressed: () => pay(info),
                          child: const Text('Record Payment')),
                      OutlinedButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => NewLoanScreen(old: info))),
                        child: const Text('Renew Loan'),
                      ),
                    ],
                  ),
                ),
                gap,
              ],
              const Text('Payment History', style: TextStyle(fontSize: 18)),
              if (info.payments.isEmpty) const Text('No payments yet'),
              for (final p in info.payments)
                ListTile(
                  title: Text('${peso(p.amount)} • ${p.method} • ${p.status}'),
                  subtitle: Text('${formatDate(p.paidAt)} '
                      '${TimeOfDay.fromDateTime(p.paidAt).format(context)}'),
                  trailing: info.renewed
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => remove(p),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}