
import 'package:drift/drift.dart' show Value, BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import '../widgets/common.dart';
import 'new_loan_screen.dart';

class LoanDetailScreen extends StatefulWidget {
  final String loanId;

  const LoanDetailScreen({
    super.key,
    required this.loanId,
  });

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  final formKey = GlobalKey<FormState>();
  final amount = TextEditingController();
  final reference = TextEditingController();

  late final loans = db.watchLoans();

  String method = 'Cash';

  // true = Include missed payments
  // false = Today's payment only
  bool includeMissedPayments = true;

  int getInstallment(LoanInfo info) {
    final loan = info.loan;
    if (loan.termCount <= 0) return 0;

    return loan.total ~/ loan.termCount;
  }

  int getExpectedToday(LoanInfo info) {
    final installment = getInstallment(info);

    if (installment <= 0) return 0;

    // Basic installment estimate only.
    return installment > info.balance
        ? info.balance
        : installment;
  }

  int getSelectedCollection(LoanInfo info) {
    // Historical missed installments are not yet calculated.
    // Both options currently use today's installment.
    return getExpectedToday(info);
  }

  Future<void> pay(LoanInfo info) async {
    if (!formKey.currentState!.validate()) return;

    final value = toCentavos(amount.text);

    final ref = method == 'GCash'
        ? reference.text.trim().toUpperCase()
        : null;

    if (ref != null) {
      final used = await (db.select(db.payments)
            ..where((p) =>
                p.reference.equals(ref) &
                p.deletedAt.isNull()))
          .get();

      if (!mounted) return;

      if (used.isNotEmpty) {
        showMessage(
          context,
          'This GCash reference number was already used.',
        );
        return;
      }
    }

    final yes = await confirm(
      context,
      'Save this payment?',
      '${info.borrower.name}\n'
          'Payment: ${peso(value)} ($method)\n'
          'New balance: ${peso(info.balance - value)}',
      'Save',
    );

    if (!yes) return;

    await db.into(db.payments).insert(
      PaymentsCompanion.insert(
        loanId: info.loan.id,
        amount: value,
        method: method,
        reference: Value(ref),
      ),
    );

    amount.clear();
    reference.clear();

    if (mounted) {
      showMessage(context, 'Payment saved');
    }
  }

  Future<void> remove(Payment p) async {
    final yes = await confirm(
      context,
      'Delete payment?',
      '${peso(p.amount)} will be added back to the balance.',
      'Delete',
    );

    if (yes) {
      await db.softDeletePayment(p.id);
    }
  }

  Widget expectedCollection(LoanInfo info) {
    final loan = info.loan;
    final installment = getExpectedToday(info);
    final selected = getSelectedCollection(info);

    final monthly = loan.type == 'Emergency';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Expected Collection Today',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            Text(
              monthly
                  ? 'Monthly installment'
                  : 'Daily installment',
              style: const TextStyle(fontSize: 14),
            ),

            Text(
              peso(installment),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),

            const Divider(height: 24),

            const Text(
              'Collection Arrangement',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            RadioGroup<bool>(
              groupValue: includeMissedPayments,
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    includeMissedPayments = value;
                  });
                }
              },
              child: Column(
                children: [
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include Missed Payments'),
                    subtitle: const Text(
                      'Collect unpaid previous installments together with today.',
                    ),
                    value: true,
                  ),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    title: const Text("Today's Payment Only"),
                    subtitle: const Text(
                      'Collect only the current installment. '
                      'Previous unpaid amounts remain outstanding.',
                    ),
                    value: false,
                  ),
                ],
              ),
            ),

            const Divider(height: 24),

            const Text('Selected collection amount'),

            Text(
              peso(selected),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: selected <= 0
                  ? null
                  : () {
                      setState(() {
                        amount.text =
                            (selected / 100).toStringAsFixed(2);
                      });
                    },
              icon: const Icon(Icons.payments),
              label: const Text('Use this payment amount'),
            ),

            const SizedBox(height: 8),

            const Text(
              'Note: Missed installment tracking is not yet '
              'connected. Both options currently calculate '
              'today\'s installment only.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.orange,
              ),
            ),
          ],
        ),
      ),
    );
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Loan Details'),
      ),
      body: StreamBuilder<List<LoanInfo>>(
        stream: loans,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
                  ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final found = (snapshot.data ?? [])
              .where((i) => i.loan.id == widget.loanId);

          if (found.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final info = found.first;
          final loan = info.loan;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                info.borrower.name,
                style: const TextStyle(fontSize: 22),
              ),

              Text(
                '${loan.type} ${loan.itemName ?? ''}\n'
                'Status: ${info.status}\n'
                'Released: ${formatDate(loan.dateReleased)}\n'
                'Due: ${formatDate(loan.dueDate)}\n'
                'Total: ${peso(loan.total)}\n'
                'Paid: ${peso(info.paid)}',
              ),

              Text(
                'Balance: ${peso(info.balance)}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),

              gap,

              if (info.balance > 0) ...[
                expectedCollection(info),
                gap,

                Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: amount,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [moneyInput],
                        decoration: deco(
                          'Payment amount',
                          hint: 'Up to ${peso(info.balance)}',
                        ),
                        validator: (v) {
                          final value = toCentavos(v!);

                          if (value <= 0) {
                            return 'Enter an amount';
                          }

                          if (value > info.balance) {
                            return 'More than the balance';
                          }

                          return null;
                        },
                      ),

                      TextButton(
                        onPressed: () {
                          setState(() {
                            amount.text =
                                (info.balance / 100)
                                    .toStringAsFixed(2);
                          });
                        },
                        child: const Text('Pay full balance'),
                      ),

                      DropdownButtonFormField<String>(
                        initialValue: method,
                        decoration: deco('Paid by'),
                        items: const [
                          DropdownMenuItem(
                            value: 'Cash',
                            child: Text('Cash'),
                          ),
                          DropdownMenuItem(
                            value: 'GCash',
                            child: Text('GCash'),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() {
                            method = v!;
                          });
                        },
                      ),

                      gap,

                      if (method == 'GCash') ...[
                        TextFormField(
                          controller: reference,
                          textCapitalization:
                              TextCapitalization.characters,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(40),
                          ],
                          decoration: deco(
                            'GCash reference number',
                            hint:
                                'Copy it exactly from the GCash receipt',
                          ),
                          validator: (v) =>
                              v!.trim().isEmpty
                                  ? 'Enter the reference number'
                                  : null,
                        ),
                        gap,
                      ],

                      FilledButton(
                        onPressed: () => pay(info),
                        child: const Text('Record Payment'),
                      ),

                      OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  NewLoanScreen(old: info),
                            ),
                          );
                        },
                        child: const Text('Renew Loan'),
                      ),
                    ],
                  ),
                ),

                gap,
              ],

              const Text(
                'Payment History',
                style: TextStyle(fontSize: 18),
              ),

              if (info.payments.isEmpty)
                const Text('No payments yet'),

              for (final p in info.payments)
                ListTile(
                  title: Text(
                    '${peso(p.amount)} • ${p.method} • ${p.status}',
                  ),
                  subtitle: Text(
                    '${formatDate(p.paidAt)} '
                    '${TimeOfDay.fromDateTime(p.paidAt).format(context)}',
                  ),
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
