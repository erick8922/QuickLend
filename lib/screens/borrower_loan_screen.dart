import 'package:flutter/material.dart';
import '../data/borrower_api.dart';
import '../data/database.dart' show peso;
import '../widgets/common.dart';
import 'pay_screen.dart';

class BorrowerLoanScreen extends StatelessWidget {
  const BorrowerLoanScreen({super.key, required this.loan, this.lender});
  final MyLoan loan;
  final Map<String, dynamic>? lender;

  @override
  Widget build(BuildContext context) {
    final payments =
        loan.payments.where((p) => p['deleted_at'] == null).toList();
    final canPay = loan.balance > 0 && !loan.renewed;

    return Scaffold(
      appBar: AppBar(title: const Text('Loan Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
              loan.type == 'Item'
                  ? 'Item: ${loan.itemName ?? ''}'
                  : '${loan.type} loan',
              style: const TextStyle(fontSize: 22)),
          Text('Status: ${loan.status}\n'
              'Released: ${formatDate(loan.released)}\n'
              'Due: ${formatDate(loan.dueDate)}\n'
              'Total to pay: ${peso(loan.total)}\n'
              'Paid so far: ${peso(loan.paid)}'),
          Text('Balance: ${peso(loan.balance)}',
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          if (canPay)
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
          const SizedBox(height: 24),
          const Text('Payment History', style: TextStyle(fontSize: 18)),
          if (payments.isEmpty) const Text('No payments yet'),
          for (final p in payments)
            ListTile(
              title: Text(
                  '${peso((p['amount'] as num).toInt())} • ${p['method']}'),
              subtitle: Text(
                '${formatDate(DateTime.parse(p['paid_at'] as String).toLocal())}'
                ' • ${p['status'] == 'Pending' ? 'Waiting for the lender to confirm' : p['status']}',
              ),
            ),
        ],
      ),
    );
  }
}