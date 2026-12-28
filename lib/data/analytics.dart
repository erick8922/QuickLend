import 'package:flutter/material.dart' show DateTimeRange;
import 'database.dart';

enum Period { today, week, month, year, custom }

extension PeriodLabel on Period {
  String get label => switch (this) {
        Period.today => 'Today',
        Period.week => 'This Week',
        Period.month => 'This Month',
        Period.year => 'This Year',
        Period.custom => 'Custom',
      };
}

/// start is included, end is NOT included.
class DateRange {
  const DateRange(this.start, this.end);
  final DateTime start;
  final DateTime end;
  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);
}

DateRange rangeFor(Period p, [DateTimeRange? custom]) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (p) {
    case Period.today:
      return DateRange(today, DateTime(today.year, today.month, today.day + 1));
    case Period.week:
      final monday =
          DateTime(today.year, today.month, today.day - (today.weekday - 1));
      return DateRange(
          monday, DateTime(monday.year, monday.month, monday.day + 7));
    case Period.month:
      return DateRange(
          DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
    case Period.year:
      return DateRange(DateTime(now.year), DateTime(now.year + 1));
    case Period.custom:
      final c = custom ?? DateTimeRange(start: today, end: today);
      return DateRange(
        DateTime(c.start.year, c.start.month, c.start.day),
        DateTime(c.end.year, c.end.month, c.end.day + 1),
      );
  }
}

enum Gran { hour, day, month, year }

class Bucket {
  const Bucket(this.start, this.end, this.label);
  final DateTime start;
  final DateTime end;
  final String label;
}

DateTime _next(Gran g, DateTime d) => switch (g) {
      Gran.hour => DateTime(d.year, d.month, d.day, d.hour + 1),
      Gran.day => DateTime(d.year, d.month, d.day + 1),
      Gran.month => DateTime(d.year, d.month + 1),
      Gran.year => DateTime(d.year + 1),
    };

List<Bucket> makeBuckets(DateRange r) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final days = r.end.difference(r.start).inDays;
  final g = days <= 1
      ? Gran.hour
      : days <= 62
          ? Gran.day
          : days <= 800
              ? Gran.month
              : Gran.year;

  var s = switch (g) {
    Gran.month => DateTime(r.start.year, r.start.month),
    Gran.year => DateTime(r.start.year),
    _ => r.start,
  };

  final out = <Bucket>[];
  while (s.isBefore(r.end)) {
    final e = _next(g, s);
    final label = switch (g) {
      Gran.hour => '${s.hour}h',
      Gran.day => '${s.day}',
      Gran.month => months[s.month - 1],
      Gran.year => '${s.year}',
    };
    out.add(Bucket(s, e, label));
    s = e;
  }
  return out;
}

int bucketIndex(List<Bucket> buckets, DateTime d) {
  for (var i = 0; i < buckets.length; i++) {
    if (d.isBefore(buckets[i].end)) {
      return d.isBefore(buckets[i].start) ? -1 : i;
    }
  }
  return -1;
}

const loanTypes = ['Arawan', 'Emergency', 'Item'];

class ProductStats {
  int releasedCount = 0;
  int released = 0;
  int collected = 0;
  int outstanding = 0;
  int overdueCount = 0;
  int activeCount = 0;
  int completedCount = 0;
}

class Report {
  Report(this.range, this.buckets)
      : releasedByBucket = List.filled(buckets.length, 0),
        collectedByBucket = List.filled(buckets.length, 0);

  final DateRange range;
  final List<Bucket> buckets;
  final List<int> releasedByBucket;
  final List<int> collectedByBucket;

  // Inside the selected period
  int released = 0;
  int releasedCount = 0;
  int collected = 0;
  int collectedCount = 0;
  int interest = 0; // estimated share of collections that is interest

  // Situation today (not affected by the period)
  int outstanding = 0;
  int overdueBalance = 0;
  int overdueCount = 0;
  int activeLoans = 0;
  int completedLoans = 0;
  int activeBorrowers = 0;

  final byType = <String, ProductStats>{
    for (final t in loanTypes) t: ProductStats(),
  };

  int get principalCollected => collected - interest;
  bool get hasActivity => releasedCount > 0 || collectedCount > 0;
}

Report buildReport(List<LoanInfo> loans, DateRange range) {
  final r = Report(range, makeBuckets(range));
  final borrowers = <String>{};

  for (final info in loans) {
    final loan = info.loan;
    final stats = r.byType.putIfAbsent(loan.type, ProductStats.new);
    final status = info.status;
    final interestTotal = loan.total - loan.principal;

    // Loans released in the period (by release date)
    if (range.contains(loan.dateReleased)) {
      r.released += loan.principal;
      r.releasedCount++;
      stats.released += loan.principal;
      stats.releasedCount++;
      final i = bucketIndex(r.buckets, loan.dateReleased);
      if (i >= 0) r.releasedByBucket[i] += loan.principal;
    }

    // Money received in the period (by payment date).
    // Renewal and unconfirmed payments are not cash collected.
    for (final p in info.payments) {
      if (p.status != 'Confirmed' || p.method == 'Renewal') continue;
      if (!range.contains(p.paidAt)) continue;
      r.collected += p.amount;
      r.collectedCount++;
      stats.collected += p.amount;
      if (loan.total > 0) r.interest += p.amount * interestTotal ~/ loan.total;
      final i = bucketIndex(r.buckets, p.paidAt);
      if (i >= 0) r.collectedByBucket[i] += p.amount;
    }

    // Situation today: loans released before the period still count here
    if (status == 'Active' || status == 'Overdue') {
      final bal = info.balance > 0 ? info.balance : 0;
      r.activeLoans++;
      r.outstanding += bal;
      stats.activeCount++;
      stats.outstanding += bal;
      borrowers.add(loan.borrowerId);
      if (status == 'Overdue') {
        r.overdueCount++;
        r.overdueBalance += bal;
        stats.overdueCount++;
      }
    } else if (status == 'Fully Paid') {
      r.completedLoans++;
      stats.completedCount++;
    }
  }

  r.activeBorrowers = borrowers.length;
  return r;
}