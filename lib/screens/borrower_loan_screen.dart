import 'package:flutter/material.dart';
import '../data/borrower_api.dart';
import '../widgets/borrower_ui.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'pay_screen.dart';

const _red = Color(0xFFDC2626);

class BorrowerLoanScreen extends StatelessWidget {
  const BorrowerLoanScreen({super.key, required this.loan, this.lender});
  final MyLoan loan;
  final Map<String, dynamic>? lender;

  Widget row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final payments =
        loan.payments.where((p) => p['deleted_at'] == null).toList();
    final canPay = loan.balance > 0 && !loan.renewed;
    final color = statusColor(context, loan.status);
    final scheduled = loan.nextDate != null;
    final behind = scheduled ? loan.behindSchedule : loan.status == 'Overdue';
    final nextColor = behind ? _red : Theme.of(context).colorScheme.primary;
    final first = loan.firstPaymentDate;

    return Scaffold(
      appBar: AppBar(title: const Text('Loan Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            typeColor(loan.type).withValues(alpha: 0.15),
                        child: Icon(typeIcon(loan.type),
                            color: typeColor(loan.type)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                            loan.type == 'Item'
                                ? 'Item: ${loan.itemName ?? ''}'
                                : '${loan.type} loan',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      StatusChip(loan.status, color),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Balance'),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(money(loan.balance),
                        style: const TextStyle(
                            fontSize: 32, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: loan.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 6),
                  Text('Paid ${money(loan.paid)} of ${money(loan.total)}',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),

          // Next payment
          if (canPay)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.event, color: nextColor),
                        const SizedBox(width: 8),
                        Text(
                          behind
                              ? 'Payment was due'
                              : (scheduled ? 'Next payment' : 'Due date'),
                          style: TextStyle(
                              color: nextColor, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      money(scheduled ? loan.nextAmount : loan.balance),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(formatDate(loan.nextDate ?? loan.dueDate)),
                  ],
                ),
              ),
            ),

          if (canPay) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.payments),
              label: const Text('Make a Payment'),
              onPressed: () async {
                final sent = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => PayScreen(loan: loan, lender: lender)),
                );
                if (sent == true && context.mounted) {
                  Navigator.pop(context, true);
                }
              },
            ),
          ],

          // Details
          const QlSection('Loan details'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  row('Released', formatDate(loan.released)),
                  if (first != null) row('First payment', formatDate(first)),
                  row('Due date', formatDate(loan.dueDate)),
                  const Divider(),
                  row('Amount borrowed', money(loan.principal)),
                  row('Interest', money(loan.interest)),
                  row('Total to pay', money(loan.total)),
                  const Divider(),
                  row(loan.monthly ? 'Monthly payment' : 'Daily payment',
                      money(loan.installment)),
                ],
              ),
            ),
          ),

          // History
          const QlSection('Payment history'),
          if (payments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No payments yet.'),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final p in payments) PaymentTile(payment: p),
                ],
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}