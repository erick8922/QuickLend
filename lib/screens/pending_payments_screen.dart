import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/database.dart';
import '../data/sync.dart';
import '../widgets/common.dart';

class PendingPaymentsScreen extends StatefulWidget {
  const PendingPaymentsScreen({super.key});

  @override
  State<PendingPaymentsScreen> createState() => _PendingPaymentsScreenState();
}

class _PendingPaymentsScreenState extends State<PendingPaymentsScreen> {
  late final loans = db.watchLoans();

  @override
  void initState() {
    super.initState();
    SyncService.instance.sync();
  }

  Future<void> viewProof(String path) async {
    try {
      final url = await Supabase.instance.client.storage
          .from('payment-proofs')
          .createSignedUrl(path, 300);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => Dialog(
          child: InteractiveViewer(
            child: Image.network(
              url,
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    ),
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Cannot load the picture.'),
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Cannot load the proof. Check your internet.');
      }
    }
  }

  Future<void> decide(LoanInfo info, Payment p, bool accept) async {
    if (accept && p.amount > info.balance) {
      showMessage(context,
          'This is more than the balance (${peso(info.balance)}). Reject it.');
      return;
    }
    final yes = await confirm(
        context,
        accept ? 'Confirm this payment?' : 'Reject this payment?',
        '${info.borrower.name}\n${peso(p.amount)} (${p.method})'
            '${p.reference == null ? '' : '\nReference: ${p.reference}'}',
        accept ? 'Confirm' : 'Reject');
    if (!yes) return;

    await (db.update(db.payments)..where((t) => t.id.equals(p.id))).write(
      PaymentsCompanion(
        status: Value(accept ? 'Confirmed' : 'Rejected'),
        dirty: const Value(true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Payments'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Check for new payments',
            onPressed: () => SyncService.instance.sync(),
          ),
        ],
      ),
      body: StreamBuilder<List<LoanInfo>>(
        stream: loans,
        builder: (context, snapshot) {
          final items = <(LoanInfo, Payment)>[
            for (final i in snapshot.data ?? <LoanInfo>[])
              for (final p in i.payments.where((p) => p.status == 'Pending'))
                (i, p),
          ];
          items.sort((a, b) => b.$2.paidAt.compareTo(a.$2.paidAt));

          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No payments are waiting.\nTap the refresh icon to check for new ones.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final (info, p) in items)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(info.borrower.name,
                            style: const TextStyle(fontSize: 18)),
                        Text('${peso(p.amount)} • ${p.method}\n'
                            '${formatDate(p.paidAt)}\n'
                            '${p.reference == null ? '' : 'Reference: ${p.reference}\n'}'
                            'Loan balance: ${peso(info.balance)}'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (p.proofPath != null)
                              TextButton(
                                onPressed: () => viewProof(p.proofPath!),
                                child: const Text('View proof'),
                              ),
                            OutlinedButton(
                              onPressed: () => decide(info, p, false),
                              child: const Text('Reject'),
                            ),
                            FilledButton(
                              onPressed: () => decide(info, p, true),
                              child: const Text('Confirm'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}