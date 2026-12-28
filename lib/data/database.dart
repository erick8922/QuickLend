
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'database.g.dart';

String peso(int centavos) =>
    '₱${(centavos / 100).toStringAsFixed(2)}';

class Borrowers extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  TextColumn get name => text()();
  TextColumn get contact => text()();
  TextColumn get address => text()();
  TextColumn get inviteCode => text().nullable()();
  TextColumn get userId => text().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get dirty =>
      boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class Loans extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  TextColumn get borrowerId =>
      text().references(Borrowers, #id)();

  TextColumn get type => text()();
  TextColumn get itemName => text().nullable()();

  IntColumn get principal => integer()();
  IntColumn get ratePercent => integer()();
  IntColumn get total => integer()();

  IntColumn get termCount => integer()();

  DateTimeColumn get dateReleased =>
      dateTime().clientDefault(() => DateTime.now())();

  DateTimeColumn get dueDate => dateTime()();

  // First agreed installment date
  DateTimeColumn get firstPaymentDate =>
      dateTime().nullable()();

  TextColumn get previousLoanId => text().nullable()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  BoolColumn get dirty =>
      boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class Payments extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  TextColumn get loanId =>
      text().references(Loans, #id)();

  IntColumn get amount => integer()();

  TextColumn get method => text()();

  TextColumn get status =>
      text().withDefault(const Constant('Confirmed'))();

  TextColumn get reference => text().nullable()();

  TextColumn get proofPath => text().nullable()();

  DateTimeColumn get paidAt =>
      dateTime().clientDefault(() => DateTime.now())();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  BoolColumn get dirty =>
      boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class LoanInfo {
  LoanInfo(this.loan, this.borrower);

  final Loan loan;
  final Borrower borrower;

  final List<Payment> payments = [];

  int get paid => payments
      .where((p) =>
          p.status == 'Confirmed' &&
          p.deletedAt == null)
      .fold(0, (sum, p) => sum + p.amount);

  int get balance => loan.total - paid;

  int get pendingCount => payments
      .where((p) =>
          p.status == 'Pending' &&
          p.deletedAt == null)
      .length;

  bool get renewed => payments.any(
        (p) =>
            p.method == 'Renewal' &&
            p.status == 'Confirmed' &&
            p.deletedAt == null,
      );

  String get status {
    if (renewed) return 'Renewed';

    if (balance <= 0) return 'Fully Paid';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final due = DateTime(
      loan.dueDate.year,
      loan.dueDate.month,
      loan.dueDate.day,
    );

    return due.isBefore(today) ? 'Overdue' : 'Active';
  }
}

@DriftDatabase(
  tables: [Borrowers, Loans, Payments],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'lending'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          // Existing migration from version 3
          if (from == 3) {
            await m.addColumn(borrowers, borrowers.inviteCode);
            await m.addColumn(borrowers, borrowers.userId);
            await m.addColumn(borrowers, borrowers.deletedAt);
            await m.addColumn(borrowers, borrowers.dirty);

            await m.addColumn(loans, loans.deletedAt);
            await m.addColumn(loans, loans.dirty);

            await m.addColumn(payments, payments.status);
            await m.addColumn(payments, payments.proofPath);
            await m.addColumn(payments, payments.deletedAt);
            await m.addColumn(payments, payments.dirty);
          }

          // New migration: version 4 to 5
          if (from < 5) {
            await m.addColumn(
              loans,
              loans.firstPaymentDate,
            );
          }
        },
      );

  Future<List<Borrower>> activeBorrowers() =>
      (select(borrowers)
            ..where((b) => b.deletedAt.isNull()))
          .get();

  Stream<List<Borrower>> watchActiveBorrowers() =>
      (select(borrowers)
            ..where((b) => b.deletedAt.isNull()))
          .watch();

  Future<void> softDeleteBorrower(String id) =>
      (update(borrowers)..where((b) => b.id.equals(id))).write(
        BorrowersCompanion(
          deletedAt: Value(DateTime.now()),
          dirty: const Value(true),
        ),
      );

  Future<void> softDeletePayment(String id) =>
      (update(payments)..where((p) => p.id.equals(id))).write(
        PaymentsCompanion(
          deletedAt: Value(DateTime.now()),
          dirty: const Value(true),
        ),
      );

  // Removes every record from this phone.
  // Used when someone logs out.
  Future<void> wipeAll() => transaction(() async {
        await delete(payments).go();
        await delete(loans).go();
        await delete(borrowers).go();
      });

  Stream<List<LoanInfo>> watchLoans() {
    final query = select(loans).join([
      innerJoin(
        borrowers,
        borrowers.id.equalsExp(loans.borrowerId),
      ),
      leftOuterJoin(
        payments,
        payments.loanId.equalsExp(loans.id) &
            payments.deletedAt.isNull(),
      ),
    ])
      ..where(
        loans.deletedAt.isNull() &
            borrowers.deletedAt.isNull(),
      )
      ..orderBy([
        OrderingTerm.desc(loans.dateReleased),
        OrderingTerm.desc(payments.paidAt),
      ]);

    return query.watch().map((rows) {
      final result = <String, LoanInfo>{};

      for (final row in rows) {
        final loan = row.readTable(loans);

        final info = result.putIfAbsent(
          loan.id,
          () => LoanInfo(
            loan,
            row.readTable(borrowers),
          ),
        );

        final payment = row.readTableOrNull(payments);

        if (payment != null) {
          info.payments.add(payment);
        }
      }

      return result.values.toList();
    });
  }
}

final db = AppDatabase();
