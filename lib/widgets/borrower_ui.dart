import 'package:flutter/material.dart';
import 'common.dart';
import 'ui.dart';

IconData typeIcon(String type) => switch (type) {
      'Arawan' => Icons.calendar_today,
      'Emergency' => Icons.flash_on,
      'Item' => Icons.shopping_bag_outlined,
      _ => Icons.payments_outlined,
    };

Color paymentColor(BuildContext context, String status) => switch (status) {
      'Confirmed' => Theme.of(context).colorScheme.primary,
      'Pending' => const Color(0xFFF59E0B),
      'Rejected' => const Color(0xFFDC2626),
      _ => Theme.of(context).colorScheme.outline,
    };

String paymentLabel(String status) =>
    status == 'Pending' ? 'Waiting for lender' : status;

class StatusChip extends StatelessWidget {
  const StatusChip(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key, required this.payment, this.loanType});
  final Map<String, dynamic> payment;
  final String? loanType;

  @override
  Widget build(BuildContext context) {
    final status = payment['status'] as String;
    final method = payment['method'] as String;
    final color = paymentColor(context, status);
    final date = DateTime.parse(payment['paid_at'] as String).toLocal();
    final amount = (payment['amount'] as num).toInt();

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(
          method == 'GCash'
              ? Icons.phone_android
              : method == 'Renewal'
                  ? Icons.autorenew
                  : Icons.payments_outlined,
          color: color,
          size: 20,
        ),
      ),
      title: Text(money(amount),
          style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
          '$method • ${formatDate(date)}${loanType == null ? '' : ' • $loanType'}'),
      trailing: StatusChip(paymentLabel(status), color),
    );
  }
}