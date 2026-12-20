import 'package:supabase_flutter/supabase_flutter.dart';
import 'business.dart';

class MyLoan {
  MyLoan(this.row, this.payments);
  final Map<String, dynamic> row;
  final List<Map<String, dynamic>> payments;

  String get id => row['id'] as String;
  String get type => row['type'] as String;
  String? get itemName => row['item_name'] as String?;
  int get total => (row['total'] as num).toInt();
  DateTime get dueDate => DateTime.parse(row['due_date'] as String).toLocal();
  DateTime get released =>
      DateTime.parse(row['date_released'] as String).toLocal();

  int get paid => payments
      .where((p) => p['status'] == 'Confirmed')
      .fold(0, (sum, p) => sum + (p['amount'] as num).toInt());
  int get balance => total - paid;
  bool get renewed => payments
      .any((p) => p['method'] == 'Renewal' && p['status'] == 'Confirmed');

  String get status {
    if (renewed) return 'Renewed';
    if (balance <= 0) return 'Fully Paid';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dueDate.isBefore(today) ? 'Overdue' : 'Active';
  }
}

class MyData {
  MyData(this.name, this.lender, this.loans);
  final String name;
  final Map<String, dynamic>? lender;
  final List<MyLoan> loans;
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