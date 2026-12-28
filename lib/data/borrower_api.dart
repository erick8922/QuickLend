import 'package:supabase_flutter/supabase_flutter.dart';
import 'business.dart';

DateTime _addMonths(DateTime d, int months) {
  final y = d.year + (d.month - 1 + months) ~/ 12;
  final m = (d.month - 1 + months) % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day < last ? d.day : last);
}

class MyLoan {
  MyLoan(this.row, this.payments);
  final Map<String, dynamic> row;
  final List<Map<String, dynamic>> payments;

  String get id => row['id'] as String;
  String get type => row['type'] as String;
  String? get itemName => row['item_name'] as String?;
  int get principal => (row['principal'] as num).toInt();
  int get total => (row['total'] as num).toInt();
  int get termCount => (row['term_count'] as num).toInt();
  int get interest => total - principal;
  bool get monthly => type == 'Emergency';
  DateTime get dueDate => DateTime.parse(row['due_date'] as String).toLocal();
  DateTime get released =>
      DateTime.parse(row['date_released'] as String).toLocal();

  // Null for older loans that have no agreed first payment date
  DateTime? get firstPaymentDate {
    final v = row['first_payment_date'];
    return v == null ? null : DateTime.parse(v as String).toLocal();
  }

  int get paid => payments
      .where((p) => p['deleted_at'] == null && p['status'] == 'Confirmed')
      .fold(0, (sum, p) => sum + (p['amount'] as num).toInt());
  int get balance => total - paid;
  bool get renewed => payments
      .any((p) => p['method'] == 'Renewal' && p['status'] == 'Confirmed');

  List<Map<String, dynamic>> get pending => payments
      .where((p) => p['deleted_at'] == null && p['status'] == 'Pending')
      .toList();
  int get pendingAmount =>
      pending.fold(0, (sum, p) => sum + (p['amount'] as num).toInt());

  double get progress =>
      total <= 0 ? 0 : (paid / total).clamp(0.0, 1.0).toDouble();

  String get status {
    if (renewed) return 'Renewed';
    if (balance <= 0) return 'Fully Paid';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dueDate.isBefore(today) ? 'Overdue' : 'Active';
  }

  // ---- Payment schedule ----
  int get _base => termCount > 0 ? total ~/ termCount : 0;

  // Regular daily / monthly payment
  int get installment => _base > 0 ? _base : balance;

  int get installmentsPaid => _base > 0 ? paid ~/ _base : 0;

  // How much to pay next (the last payment is whatever is left)
  int get nextAmount {
    if (balance <= 0) return 0;
    if (_base <= 0) return balance;
    if (installmentsPaid >= termCount - 1) return balance;
    return _base < balance ? _base : balance;
  }

  // Date of the next payment. Null if the loan has no first payment date.
  DateTime? get nextDate {
    final first = firstPaymentDate;
    if (first == null || balance <= 0) return null;
    final last = termCount > 0 ? termCount - 1 : 0;
    final idx = installmentsPaid > last ? last : installmentsPaid;
    final d = monthly
        ? _addMonths(first, idx)
        : DateTime(first.year, first.month, first.day + idx);
    return d.isAfter(dueDate) ? dueDate : d;
  }

  bool get behindSchedule {
    final d = nextDate;
    if (d == null) return false;
    final now = DateTime.now();
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }
}

class MyData {
  MyData(this.name, this.lender, this.loans);
  final String name;
  final Map<String, dynamic>? lender;
  final List<MyLoan> loans;

  List<MyLoan> get activeLoans =>
      loans.where((l) => l.balance > 0 && !l.renewed).toList();

  int get totalBalance => activeLoans.fold(0, (sum, l) => sum + l.balance);

  MyLoan? get nextLoan {
    final list = activeLoans;
    if (list.isEmpty) return null;
    DateTime key(MyLoan l) => l.nextDate ?? l.dueDate;
    list.sort((a, b) => key(a).compareTo(key(b)));
    return list.first;
  }

  List<(MyLoan, Map<String, dynamic>)> get allPayments {
    final rows = <(MyLoan, Map<String, dynamic>)>[
      for (final l in loans)
        for (final p in l.payments)
          if (p['deleted_at'] == null) (l, p),
    ];
    rows.sort((a, b) => DateTime.parse(b.$2['paid_at'] as String)
        .compareTo(DateTime.parse(a.$2['paid_at'] as String)));
    return rows;
  }
}

// The database only returns this borrower's own records.
Future<MyData> fetchMyData() async {
  final c = Supabase.instance.client;

  final borrower = await c.from('borrowers').select().maybeSingle();
  if (borrower == null) {
    throw StateError('This account is not linked to a borrower record.');
  }
  final lender = await c.from('lenders').select().maybeSingle();
  await saveBusinessName((lender?['business_name'] as String?) ?? '');
  final loans = List<Map<String, dynamic>>.from(
      await c.from('loans').select().order('date_released', ascending: false));
  final payments = List<Map<String, dynamic>>.from(
      await c.from('payments').select().order('paid_at', ascending: false));

  return MyData(
    borrower['full_name'] as String,
    lender,
    [
      for (final l in loans)
        MyLoan(l, payments.where((p) => p['loan_id'] == l['id']).toList()),
    ],
  );
}