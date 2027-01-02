import 'dart:async';
import 'dart:math';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'database.dart';
import 'business.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SyncException implements Exception {
  SyncException(this.message);
  final String message;
}

class SyncService {
  SyncService._();
  static final instance = SyncService._();

  final busy = ValueNotifier<bool>(false);
  final message = ValueNotifier<String>('Not synced yet');
  String? lastError;
  bool _autoStarted = false;

  // How many records are waiting to be uploaded
  Stream<int> watchPending() {
    return db.customSelect(
      'SELECT (SELECT COUNT(*) FROM borrowers WHERE dirty = 1) + '
      '(SELECT COUNT(*) FROM loans WHERE dirty = 1) + '
      '(SELECT COUNT(*) FROM payments WHERE dirty = 1) AS c',
      readsFrom: {db.borrowers, db.loans, db.payments},
    ).watch().map((rows) => rows.first.read<int>('c'));
  }

  // Sync automatically a few seconds after any local change
  void _startAuto() {
    if (_autoStarted) return;
    _autoStarted = true;
    Timer? timer;
    watchPending().listen((count) {
      timer?.cancel();
      if (count > 0) timer = Timer(const Duration(seconds: 3), sync);
    });
  }

  Future<void> sync() async {
    _startAuto();
    if (busy.value) return;
    busy.value = true;
    message.value = 'Syncing...';
    lastError = null;

    try {
      await _run().timeout(const Duration(seconds: 60));
      message.value = 'Saved to the cloud';
    } on AuthException catch (e) {
      lastError = e.message;
      message.value = 'Please log in again.';
    } on SyncException catch (e) {
      lastError = e.message;
      message.value = e.message;
    } on PostgrestException catch (e) {
      lastError = '${e.message}\n${e.details ?? ''}';
      message.value = 'The cloud rejected some data. Tap to see details.';
    } catch (e) {
      lastError = e.toString();
      message.value = 'Cannot reach the cloud. Your data is safe on this phone.';
    } finally {
      busy.value = false;
    }
  }

  Future<void> _run() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (client.auth.currentSession == null || user == null) {
      throw SyncException('Please log in again.');
    }

    // Data on this phone belongs to one account only
    await _clearIfDifferentUser(user.id);

    final lender =
        await client.from('lenders').select('id, business_name').maybeSingle();
    if (lender == null) {
      throw SyncException('No lender profile found for this account.');
    }
    await saveBusinessName((lender['business_name'] as String?) ?? '');

    await _backfillFirstPayment();
    await _push(client, lender['id'] as String);
    await _pull(client);
  }

  // If a different account logs in on this phone, remove the previous
  // account's data from the phone. Their data stays safe in the cloud.
  Future<void> _clearIfDifferentUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final owner = prefs.getString('data_owner_user_id');
    if (owner == userId) return;

    if (owner != null) {
      await db.transaction(() async {
        await db.delete(db.payments).go();
        await db.delete(db.loans).go();
        await db.delete(db.borrowers).go();
      });
      await prefs.remove('fpd_backfill_v1');
    }
    await prefs.setString('data_owner_user_id', userId);
  }

  // One time: upload the first payment dates of loans that were
  // already synced before this column existed in the cloud.
  Future<void> _backfillFirstPayment() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('fpd_backfill_v1') == true) return;
    await db.customStatement(
        'UPDATE loans SET dirty = 1 WHERE first_payment_date IS NOT NULL');
    await prefs.setBool('fpd_backfill_v1', true);
  }

  String? _iso(DateTime? d) => d?.toUtc().toIso8601String();
  DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);

  Future<void> _upsert(SupabaseClient c, String table,
      List<Map<String, dynamic>> rows) async {
    for (var i = 0; i < rows.length; i += 200) {
      await c.from(table).upsert(rows.sublist(i, min(i + 200, rows.length)));
    }
  }

  // ---------- UPLOAD ----------

  Future<void> _push(SupabaseClient c, String lenderId) async {
    final borrowers =
        await (db.select(db.borrowers)..where((t) => t.dirty.equals(true)))
            .get();
    if (borrowers.isNotEmpty) {
      await _upsert(c, 'borrowers', [
        for (final b in borrowers)
          {
            'id': b.id,
            'lender_id': lenderId,
            'full_name': b.name,
            'contact': b.contact,
            'address': b.address,
            'deleted_at': _iso(b.deletedAt),
          }
      ]);
      await (db.update(db.borrowers)
            ..where((t) => t.id.isIn(borrowers.map((e) => e.id))))
          .write(const BorrowersCompanion(dirty: Value(false)));
    }

    final loans =
        await (db.select(db.loans)..where((t) => t.dirty.equals(true))).get();
    if (loans.isNotEmpty) {
      await _upsert(c, 'loans', [
        for (final l in loans)
          {
            'id': l.id,
            'borrower_id': l.borrowerId,
            'previous_loan_id': l.previousLoanId,
            'type': l.type,
            'item_name': l.itemName,
            'principal': l.principal,
            'rate_percent': l.ratePercent,
            'total': l.total,
            'term_count': l.termCount,
            'date_released': _iso(l.dateReleased),
            'due_date': _iso(l.dueDate),
            'first_payment_date': _iso(l.firstPaymentDate),
            'deleted_at': _iso(l.deletedAt),
          }
      ]);
      await (db.update(db.loans)
            ..where((t) => t.id.isIn(loans.map((e) => e.id))))
          .write(const LoansCompanion(dirty: Value(false)));
    }

    final payments =
        await (db.select(db.payments)..where((t) => t.dirty.equals(true)))
            .get();
    if (payments.isNotEmpty) {
      await _upsert(c, 'payments', [
        for (final p in payments)
          {
            'id': p.id,
            'loan_id': p.loanId,
            'amount': p.amount,
            'method': p.method,
            'status': p.status,
            'reference': p.reference,
            'proof_path': p.proofPath,
            'paid_at': _iso(p.paidAt),
            'deleted_at': _iso(p.deletedAt),
          }
      ]);
      await (db.update(db.payments)
            ..where((t) => t.id.isIn(payments.map((e) => e.id))))
          .write(const PaymentsCompanion(dirty: Value(false)));
    }
  }

  // ---------- DOWNLOAD ----------

  Future<List<Map<String, dynamic>>> _fetchAll(
      SupabaseClient c, String table) async {
    final all = <Map<String, dynamic>>[];
    var from = 0;
    while (true) {
      final page =
          await c.from(table).select().order('id').range(from, from + 999);
      all.addAll(List<Map<String, dynamic>>.from(page));
      if (page.length < 1000) break;
      from += 1000;
    }
    return all;
  }

  Future<void> _pull(SupabaseClient c) async {
    final remoteBorrowers = await _fetchAll(c, 'borrowers');
    final remoteLoans = await _fetchAll(c, 'loans');
    final remotePayments = await _fetchAll(c, 'payments');

    // Records changed on this phone but not uploaded yet are never overwritten
    final dirtyBorrowers = (await (db.select(db.borrowers)
              ..where((t) => t.dirty.equals(true)))
            .get())
        .map((e) => e.id)
        .toSet();
    final dirtyLoans = (await (db.select(db.loans)
              ..where((t) => t.dirty.equals(true)))
            .get())
        .map((e) => e.id)
        .toSet();
    final dirtyPayments = (await (db.select(db.payments)
              ..where((t) => t.dirty.equals(true)))
            .get())
        .map((e) => e.id)
        .toSet();

    await db.transaction(() async {
      for (final r in remoteBorrowers) {
        if (dirtyBorrowers.contains(r['id'])) continue;
        await db.into(db.borrowers).insertOnConflictUpdate(BorrowersCompanion(
              id: Value(r['id'] as String),
              name: Value(r['full_name'] as String),
              contact: Value(r['contact'] as String),
              address: Value(r['address'] as String),
              inviteCode: Value(r['invite_code'] as String?),
              userId: Value(r['user_id'] as String?),
              deletedAt: Value(_date(r['deleted_at'])),
              dirty: const Value(false),
            ));
      }

      for (final r in remoteLoans) {
        if (dirtyLoans.contains(r['id'])) continue;
        await db.into(db.loans).insertOnConflictUpdate(LoansCompanion(
              id: Value(r['id'] as String),
              borrowerId: Value(r['borrower_id'] as String),
              previousLoanId: Value(r['previous_loan_id'] as String?),
              type: Value(r['type'] as String),
              itemName: Value(r['item_name'] as String?),
              principal: Value((r['principal'] as num).toInt()),
              ratePercent: Value((r['rate_percent'] as num).toInt()),
              total: Value((r['total'] as num).toInt()),
              termCount: Value((r['term_count'] as num).toInt()),
              dateReleased: Value(_date(r['date_released'])!),
              dueDate: Value(_date(r['due_date'])!),
              firstPaymentDate: r['first_payment_date'] == null
                  ? const Value.absent()
                  : Value(_date(r['first_payment_date'])),
              deletedAt: Value(_date(r['deleted_at'])),
              dirty: const Value(false),
            ));
      }

      for (final r in remotePayments) {
        if (dirtyPayments.contains(r['id'])) continue;
        await db.into(db.payments).insertOnConflictUpdate(PaymentsCompanion(
              id: Value(r['id'] as String),
              loanId: Value(r['loan_id'] as String),
              amount: Value((r['amount'] as num).toInt()),
              method: Value(r['method'] as String),
              status: Value(r['status'] as String),
              reference: Value(r['reference'] as String?),
              proofPath: Value(r['proof_path'] as String?),
              paidAt: Value(_date(r['paid_at'])!),
              deletedAt: Value(_date(r['deleted_at'])),
              dirty: const Value(false),
            ));
      }

      // Rows that were already synced but no longer exist in Supabase
      // were deleted there, so remove them here too (payments first).
      final paymentIds = remotePayments.map((r) => r['id'] as String).toList();
      final loanIds = remoteLoans.map((r) => r['id'] as String).toList();
      final borrowerIds =
          remoteBorrowers.map((r) => r['id'] as String).toList();

      if (paymentIds.isNotEmpty) {
        await (db.delete(db.payments)
              ..where((t) => t.dirty.equals(false) & t.id.isNotIn(paymentIds)))
            .go();
      }
      if (loanIds.isNotEmpty) {
        await (db.delete(db.loans)
              ..where((t) => t.dirty.equals(false) & t.id.isNotIn(loanIds)))
            .go();
      }
      if (borrowerIds.isNotEmpty) {
        await (db.delete(db.borrowers)
              ..where((t) => t.dirty.equals(false) & t.id.isNotIn(borrowerIds)))
            .go();
      }
    });
  }
}