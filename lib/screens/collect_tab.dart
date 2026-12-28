import 'package:flutter/material.dart';
import '../data/analytics.dart';
import '../data/database.dart';
import '../data/sync.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'loan_detail_screen.dart';
import 'pending_payments_screen.dart';

class CollectTab extends StatefulWidget {
  const CollectTab({super.key});

  @override
  State<CollectTab> createState() => _CollectTabState();
}

class _CollectTabState extends State<CollectTab> {
  late final loans = db.watchLoans();

  void open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  int dailyAmount(LoanInfo i) {
    if (i.loan.type == 'Emergency' || i.loan.termCount <= 0) return 0;
    final daily = i.loan.total ~/ i.loan.termCount;
    return daily < i.balance ? daily : i.balance;
  }

  Widget toCollect(List<LoanInfo> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayRange =
        DateRange(today, DateTime(today.year, today.month, today.day + 1));

    var collectedToday = 0, expected = 0, waiting = 0;
    final due = <LoanInfo>[];
    for (final i in list) {
      waiting += i.pendingCount;
      for (final p in i.payments) {
        if (p.status == 'Confirmed' &&
            p.method != 'Renewal' &&
            todayRange.contains(p.paidAt)) {
          collectedToday += p.amount;
        }
      }
      final s = i.status;
      if (s == 'Active' || s == 'Overdue') {
        due.add(i);
        expected += dailyAmount(i);
      }
    }
    due.sort((a, b) {
      final ao = a.status == 'Overdue' ? 0 : 1;
      final bo = b.status == 'Overdue' ? 0 : 1;
      if (ao != bo) return ao - bo;
      return a.loan.dueDate.compareTo(b.loan.dueDate);
    });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: QlMetric(
                label: 'Collected today',
                value: money(collectedToday),
                icon: Icons.check_circle_outline,
              ),
            ),
            Expanded(
              child: QlMetric(
                label: 'Expected today',
                value: money(expected),
                sub: 'Daily payments',
                icon: Icons.event_available,
                color: const Color(0xFFF59E0B),
              ),
            ),
          ],
        ),
        if (waiting > 0)
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.notifications_active),
              title: Text('$waiting payment(s) waiting for you'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(const PendingPaymentsScreen()),
            ),
          ),
        const QlSection('Loans to collect'),
        if (due.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Nothing to collect right now.'),
          ),
        for (final i in due)
          Card(
            child: ListTile(
              title: Text('${i.borrower.name} • ${i.loan.type}'),
              subtitle: Text.rich(TextSpan(children: [
                TextSpan(
                  text: i.status,
                  style: TextStyle(
                      color: statusColor(context, i.status),
                      fontWeight: FontWeight.w600),
                ),
                TextSpan(
                  text: dailyAmount(i) > 0
                      ? ' • Daily ${money(dailyAmount(i))}'
                      : '',
                ),
                TextSpan(text: '\nDue ${formatDate(i.loan.dueDate)}'),
              ])),
              isThreeLine: true,
              trailing: Text(money(i.balance),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () => open(LoanDetailScreen(loanId: i.loan.id)),
            ),
          ),
      ],
    );
  }

  Widget history(List<LoanInfo> list) {
    final rows = <(LoanInfo, Payment)>[
      for (final i in list)
        for (final p in i.payments)
          if (p.status == 'Confirmed' && p.method != 'Renewal') (i, p),
    ];
    rows.sort((a, b) => b.$2.paidAt.compareTo(a.$2.paidAt));

    if (rows.isEmpty) {
      return const Center(child: Text('No payments yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: rows.length,
      itemBuilder: (context, n) {
        final (info, p) = rows[n];
        return Card(
          child: ListTile(
            leading: Icon(Icons.south_west,
                color: Theme.of(context).colorScheme.primary),
            title: Text(info.borrower.name),
            subtitle: Text(
                '${p.method} • ${formatDate(p.paidAt)} • ${info.loan.type}'),
            trailing: Text('+${money(p.amount)}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            onTap: () => open(LoanDetailScreen(loanId: info.loan.id)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Collect'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Check for new payments',
              onPressed: () => SyncService.instance.sync(),
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'To Collect'), Tab(text: 'History')],
          ),
        ),
        body: StreamBuilder<List<LoanInfo>>(
          stream: loans,
          builder: (context, snapshot) {
            final list = snapshot.data ?? <LoanInfo>[];
            return TabBarView(children: [toCollect(list), history(list)]);
          },
        ),
      ),
    );
  }
}