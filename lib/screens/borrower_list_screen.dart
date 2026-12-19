import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database.dart';
import '../widgets/common.dart';
import 'add_borrower_screen.dart';

class BorrowerListScreen extends StatefulWidget {
  const BorrowerListScreen({super.key});

  @override
  State<BorrowerListScreen> createState() => _BorrowerListScreenState();
}

class _BorrowerListScreenState extends State<BorrowerListScreen> {
  late final borrowers = db.watchActiveBorrowers();
  String search = '';

  void open([Borrower? b]) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => AddBorrowerScreen(borrower: b)));

  Future<void> remove(Borrower b) async {
    final loans = await (db.select(db.loans)
          ..where((l) => l.borrowerId.equals(b.id) & l.deletedAt.isNull()))
        .get();
    if (!mounted) return;
    if (loans.isNotEmpty) {
      showMessage(context, 'Cannot delete. ${b.name} has a loan.');
      return;
    }
    if (await confirm(context, 'Delete borrower?',
        '${b.name} will be removed.', 'Delete')) {
      await db.softDeleteBorrower(b.id);
    }
  }

  String accountLine(Borrower b) {
    if (b.userId != null) return 'App account linked';
    if (b.inviteCode != null) return 'Invite code: ${b.inviteCode}';
    return 'Sync to get an invite code';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Borrowers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: open,
        icon: const Icon(Icons.add),
        label: const Text('Add Borrower'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: deco('Search by name', icon: Icons.search),
              onChanged: (v) => setState(() => search = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Borrower>>(
              stream: borrowers,
              builder: (context, snapshot) {
                final list = (snapshot.data ?? [])
                    .where((b) => b.name.toLowerCase().contains(search))
                    .toList();
                if (list.isEmpty) {
                  return const Center(child: Text('No borrowers found'));
                }
                return ListView(
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [
                    for (final b in list)
                      ListTile(
                        title: Text(b.name),
                        subtitle: Text(
                            '${b.contact} • ${b.address}\n${accountLine(b)}'),
                        isThreeLine: true,
                        onTap: () => open(b),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (b.userId == null && b.inviteCode != null)
                              IconButton(
                                icon: const Icon(Icons.copy),
                                tooltip: 'Copy invite code',
                                onPressed: () async {
                                  await Clipboard.setData(
                                      ClipboardData(text: b.inviteCode!));
                                  if (context.mounted) {
                                    showMessage(context, 'Invite code copied');
                                  }
                                },
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () => remove(b),
                            ),
                          ],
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