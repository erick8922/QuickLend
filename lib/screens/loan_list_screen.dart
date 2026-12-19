import 'package:flutter/material.dart';
import '../data/database.dart';
import '../widgets/common.dart';
import 'loan_detail_screen.dart';

class LoanListScreen extends StatefulWidget {
  const LoanListScreen({super.key});

  @override
  State<LoanListScreen> createState() => _LoanListScreenState();
}

class _LoanListScreenState extends State<LoanListScreen> {
  late final loans = db.watchLoans();
  String filter = 'All';
  String search = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Loans')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  decoration: deco('Search by name', icon: Icons.search),
                  onChanged: (v) =>
                      setState(() => search = v.toLowerCase()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: filter,
                  decoration: deco('Show'),
                  items: [
                    for (final s in [
                      'All', 'Active', 'Overdue', 'Fully Paid', 'Renewed'
                    ])
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setState(() => filter = v!),
                ),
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
                        i.borrower.name.toLowerCase().contains(search))
                    .toList();
                if (list.isEmpty) {
                  return const Center(child: Text('No loans found'));
                }
                return ListView(
                  children: [
                    for (final i in list)
                      ListTile(
                        title: Text('${i.borrower.name} • ${i.loan.type}'),
                        subtitle: Text(
                            '${i.status} • Due ${formatDate(i.loan.dueDate)}'),
                        trailing: Text(peso(i.balance)),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    LoanDetailScreen(loanId: i.loan.id))),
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