import 'package:flutter/material.dart';
import '../data/database.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'loan_detail_screen.dart';
import 'new_loan_screen.dart';

class LoanListScreen extends StatefulWidget {
  const LoanListScreen({super.key});

  @override
  State<LoanListScreen> createState() => _LoanListScreenState();
}

class _LoanListScreenState extends State<LoanListScreen> {
  late final loans = db.watchLoans();
  String filter = 'All';
  String type = 'All';
  String search = '';

  Widget chips(List<String> options, String selected, void Function(String) onPick) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(o),
                selected: selected == o,
                onSelected: (_) => setState(() => onPick(o)),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Loans')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-loan-fab',
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const NewLoanScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New Loan'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                TextField(
                  decoration: deco('Search by name', icon: Icons.search),
                  onChanged: (v) => setState(() => search = v.toLowerCase()),
                ),
                const SizedBox(height: 10),
                chips(['All', 'Arawan', 'Emergency', 'Item'], type,
                    (v) => type = v),
                chips(['All', 'Active', 'Overdue', 'Fully Paid', 'Renewed'],
                    filter, (v) => filter = v),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<LoanInfo>>(
              stream: loans,
              builder: (context, snapshot) {
                final list = (snapshot.data ?? [])
                    .where((i) =>
                        (filter == 'All' || i.status == filter) &&
                        (type == 'All' || i.loan.type == type) &&
                        i.borrower.name.toLowerCase().contains(search))
                    .toList();
                if (list.isEmpty) {
                  return const Center(child: Text('No loans found'));
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  children: [
                    for (final i in list)
                      Card(
                        child: ListTile(
                          title: Text(i.borrower.name),
                          subtitle: Text.rich(TextSpan(children: [
                            TextSpan(text: '${i.loan.type} • '),
                            TextSpan(
                              text: i.status,
                              style: TextStyle(
                                  color: statusColor(context, i.status),
                                  fontWeight: FontWeight.w600),
                            ),
                            TextSpan(
                                text: '\nDue ${formatDate(i.loan.dueDate)}'),
                          ])),
                          isThreeLine: true,
                          trailing: Text(money(i.balance),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold)),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      LoanDetailScreen(loanId: i.loan.id))),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}