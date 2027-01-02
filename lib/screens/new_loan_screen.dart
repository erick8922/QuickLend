
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import '../widgets/common.dart';

class NewLoanScreen extends StatefulWidget {
  final LoanInfo? old;

  const NewLoanScreen({super.key, this.old});

  @override
  State<NewLoanScreen> createState() => _NewLoanScreenState();
}

class _NewLoanScreenState extends State<NewLoanScreen> {
  final formKey = GlobalKey<FormState>();
  final item = TextEditingController();
  final amount = TextEditingController();
  final termText = TextEditingController(text: '30');

  late final borrowers = db.activeBorrowers();

  late String? borrowerId = widget.old?.borrower.id;

  String type = 'Arawan';
  bool? deduct;

  late DateTime firstPaymentDate;

  bool get monthly => type == 'Emergency';

  int get principal => toCentavos(amount.text);

  int get term => int.tryParse(termText.text) ?? 0;

  int get interest {
    if (monthly) {
      return (principal * 10 * term / 100).round();
    }

    final days = term < 30 ? 30 : term;
    return (principal * days / 300).round();
  }

  int get total => principal + interest;

  int get cash =>
      deduct == true ? principal - widget.old!.balance : principal;

  DateTime dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  // Adds months while handling dates such as January 31.
  DateTime addMonths(DateTime date, int months) {
    final firstOfMonth = DateTime(
      date.year,
      date.month + months,
      1,
    );

    final lastDay = DateTime(
      firstOfMonth.year,
      firstOfMonth.month + 1,
      0,
    ).day;

    final day = date.day > lastDay ? lastDay : date.day;

    return DateTime(
      firstOfMonth.year,
      firstOfMonth.month,
      day,
    );
  }

  DateTime get defaultDailyDate {
    return dateOnly(DateTime.now().add(const Duration(days: 1)));
  }

  DateTime get defaultEmergencyDate {
    return addMonths(dateOnly(DateTime.now()), 1);
  }

  DateTime get dueDate {
    if (!monthly) {
      // First payment is installment number 1.
      return firstPaymentDate.add(
        Duration(days: term - 1),
      );
    }

    // First payment is installment number 1.
    return addMonths(firstPaymentDate, term - 1);
  }

  String get summary {
    final interestLabel =
        monthly ? '10% per month' : '0.3333% per day';

    var text = 'Cash to give: ${peso(cash)}'
        '\nInterest ($interestLabel): ${peso(interest)}'
        '\nTotal to pay: ${peso(total)}'
        '\nFirst payment: ${formatDate(firstPaymentDate)}'
        '\nDue date: ${formatDate(dueDate)}';

    if (!monthly && term > 0) {
      final daily = total ~/ term;

      text += '\nDaily payment: ${peso(daily)}'
          '\nLast day: ${peso(total - daily * (term - 1))}';
    }

    if (monthly && term > 0) {
      final monthlyPayment = total ~/ term;

      text += '\nMonthly payment: ${peso(monthlyPayment)}'
          '\nLast payment: ${peso(total - monthlyPayment * (term - 1))}';
    }

    if (deduct == false) {
      text += '\nOld balance still to pay: ${peso(widget.old!.balance)}';
    }

    return text;
  }

  @override
  void initState() {
    super.initState();

    firstPaymentDate = defaultDailyDate;
  }

  void changeLoanType(String newType) {
    setState(() {
      type = newType;

      termText.text = monthly ? '1' : '30';

      firstPaymentDate = monthly
          ? defaultEmergencyDate
          : defaultDailyDate;
    });
  }

  Future<void> chooseCustomDate() async {
    final today = dateOnly(DateTime.now());

    final selected = await showDatePicker(
      context: context,
      initialDate: firstPaymentDate.isAfter(today)
          ? firstPaymentDate
          : today.add(const Duration(days: 1)),
      firstDate: today.add(const Duration(days: 1)),
      lastDate: DateTime(today.year + 10),
      helpText: 'Choose first payment date',
    );

    if (selected == null || !mounted) return;

    setState(() {
      firstPaymentDate = dateOnly(selected);
    });
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;

    if (!firstPaymentDate.isAfter(dateOnly(DateTime.now()))) {
      showMessage(
        context,
        'First payment date must be a future date.',
      );
      return;
    }

    final yes = await confirm(
      context,
      'Please check',
      summary,
      'Save Loan',
    );

    if (!yes) return;

    await db.transaction(() async {
      await db.into(db.loans).insert(
            LoansCompanion.insert(
              borrowerId: borrowerId!,
              type: type,
              itemName: Value(
                type == 'Item' ? item.text.trim() : null,
              ),
              principal: principal,
              ratePercent: 10,
              total: total,
              termCount: term,
              dueDate: dueDate,
              firstPaymentDate: Value(firstPaymentDate),
              previousLoanId: Value(widget.old?.loan.id),
            ),
          );

      if (deduct == true) {
        await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                loanId: widget.old!.loan.id,
                amount: widget.old!.balance,
                method: 'Renewal',
              ),
            );
      }
    });

    if (!mounted) return;

    showMessage(context, 'Loan saved');
    Navigator.pop(context);
  }

  Widget buildFirstPaymentSelector() {
    final today = dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final nextMonth = defaultEmergencyDate;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'First Payment Date',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              monthly
                  ? 'Choose when the borrower will make the first monthly payment.'
                  : 'Choose when the borrower will make the first daily payment.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),

            RadioGroup<DateTime>(
              groupValue: firstPaymentDate,
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    firstPaymentDate = value;
                  });
                }
              },
              child: Column(
                children: [
                  if (!monthly)
                    RadioListTile<DateTime>(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tomorrow'),
                      subtitle: Text(formatDate(tomorrow)),
                      value: tomorrow,
                    )
                  else
                    RadioListTile<DateTime>(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Same date next month'),
                      subtitle: Text(formatDate(nextMonth)),
                      value: nextMonth,
                    ),
                ],
              ),
            ),

            const Divider(),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month),
              title: const Text('Choose another date'),
              subtitle: Text(formatDate(firstPaymentDate)),
              trailing: const Icon(Icons.edit_calendar),
              onTap: chooseCustomDate,
            ),

            const SizedBox(height: 8),

            Text(
              'Selected date: ${formatDate(firstPaymentDate)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    item.dispose();
    amount.dispose();
    termText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    final old = widget.old;
    final maxTerm = monthly ? 12 : 365;

    return Scaffold(
      appBar: AppBar(
        title: Text(old == null ? 'New Loan' : 'Renew Loan'),
      ),
      body: FutureBuilder<List<Borrower>>(
        future: borrowers,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final list = snapshot.data!;

          if (list.isEmpty) {
            return const Center(
              child: Text('Add a borrower first.'),
            );
          }

          return Form(
            key: formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  initialValue: borrowerId,
                  decoration: deco('Who is borrowing?'),
                  items: [
                    for (final b in list)
                      DropdownMenuItem(
                        value: b.id,
                        child: Text(b.name),
                      ),
                  ],
                  onChanged: old == null
                      ? (v) => setState(() => borrowerId = v)
                      : null,
                  validator: (v) =>
                      v == null ? 'Please choose a borrower' : null,
                ),

                gap,

                if (old != null) ...[
                  Text(
                    'Old balance: ${peso(old.balance)}',
                    style: const TextStyle(fontSize: 18),
                  ),
                  gap,

                  DropdownButtonFormField<bool>(
                    isExpanded: true,
                    decoration: deco('What about the old balance?'),
                    items: const [
                      DropdownMenuItem(
                        value: true,
                        child: Text('Deduct it from the new loan'),
                      ),
                      DropdownMenuItem(
                        value: false,
                        child: Text('Do not deduct (pay separately)'),
                      ),
                    ],
                    onChanged: (v) => setState(() => deduct = v),
                    validator: (v) =>
                        v == null ? 'Please choose one' : null,
                  ),

                  gap,
                ],

                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: deco('Type of loan'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Arawan',
                      child: Text('Daily (Arawan)'),
                    ),
                    DropdownMenuItem(
                      value: 'Emergency',
                      child: Text('Emergency'),
                    ),
                    DropdownMenuItem(
                      value: 'Item',
                      child: Text('Item'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) changeLoanType(v);
                  },
                ),

                gap,

                if (type == 'Item') ...[
                  TextFormField(
                    controller: item,
                    decoration: deco(
                      'Item name',
                      hint: 'Example: Bag',
                    ),
                    validator: (v) =>
                        v!.trim().isEmpty
                            ? 'Please enter the item'
                            : null,
                  ),
                  gap,
                ],

                TextFormField(
                  controller: amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [moneyInput],
                  decoration: deco(
                    type == 'Item' ? 'Item price' : 'Loan amount',
                    hint: '₱1 to ₱100,000',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (_) {
                    if (principal < 100 ||
                        principal > 10000000) {
                      return 'Enter ₱1 to ₱100,000';
                    }

                    if (deduct == true &&
                        principal <= old!.balance) {
                      return 'Must be more than the old balance';
                    }

                    return null;
                  },
                ),

                gap,

                TextFormField(
                  controller: termText,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: deco(
                    monthly ? 'How many months?' : 'How many days?',
                    hint: '1 to $maxTerm',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (_) =>
                      term < 1 || term > maxTerm
                          ? 'Enter 1 to $maxTerm'
                          : null,
                ),

                gap,

                buildFirstPaymentSelector(),

                gap,

                if (principal > 0 &&
                    cash > 0 &&
                    term >= 1 &&
                    term <= maxTerm)
                  Text(
                    summary,
                    style: const TextStyle(fontSize: 18),
                  ),

                gap,

                FilledButton(
                  onPressed: save,
                  child: const Text('Save Loan'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
