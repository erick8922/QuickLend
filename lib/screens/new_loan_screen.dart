import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database.dart';
import '../widgets/common.dart';

class NewLoanScreen extends StatefulWidget {
  final LoanInfo? old; // has value = renewal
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

  bool get monthly => type == 'Emergency';
  int get principal => toCentavos(amount.text);
  int get term => int.tryParse(termText.text) ?? 0;
  int get interest {
  // Emergency: 10% kada buwan (hindi nagbago)
  if (monthly) return (principal * 10 * term / 100).round();

    // Arawan/Item: 10% kapag 30 days pababa,
    // lampas 30 days = dagdag na 0.3333% kada araw
    final days = term < 30 ? 30 : term;
    return (principal * days / 300).round();
  }
  int get total => principal + interest;
  int get cash =>
      deduct == true ? principal - widget.old!.balance : principal;

  DateTime get dueDate {
    final now = DateTime.now();
    if (!monthly) return DateTime(now.year, now.month, now.day + term);
    final lastDay = DateTime(now.year, now.month + term + 1, 0).day;
    return DateTime(
        now.year, now.month + term, now.day < lastDay ? now.day : lastDay);
  }

  String get summary {
    final rate = monthly ? 10 * term : (term < 30 ? 10 : term / 3);
    var text = 'Cash to give: ${peso(cash)}'
        '\nInterest (${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 2)}%): ${peso(interest)}'
        '\nTotal to pay: ${peso(total)}\nDue date: ${formatDate(dueDate)}';
    if (!monthly && term > 0) {
      final daily = total ~/ term;
      text += '\nDaily payment: ${peso(daily)}'
          '\nLast day: ${peso(total - daily * (term - 1))}';
    }
    if (deduct == false) {
      text += '\nOld balance still to pay: ${peso(widget.old!.balance)}';
    }
    return text;
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    final yes =
        await confirm(context, 'Please check', summary, 'Save Loan');
    if (!yes) return;

    await db.transaction(() async {
      await db.into(db.loans).insert(LoansCompanion.insert(
            borrowerId: borrowerId!,
            type: type,
            itemName: Value(type == 'Item' ? item.text.trim() : null),
            principal: principal,
            ratePercent: 10,
            total: total,
            termCount: term,
            dueDate: dueDate,
            previousLoanId: Value(widget.old?.loan.id),
          ));
      if (deduct == true) {
        await db.into(db.payments).insert(PaymentsCompanion.insert(
              loanId: widget.old!.loan.id,
              amount: widget.old!.balance,
              method: 'Renewal',
            ));
      }
    });
    if (!mounted) return;
    showMessage(context, 'Loan saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final old = widget.old;
    final maxTerm = monthly ? 12 : 365;

    return Scaffold(
      appBar: AppBar(title: Text(old == null ? 'New Loan' : 'Renew Loan')),
      body: FutureBuilder<List<Borrower>>(
        future: borrowers,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snapshot.data!;
          if (list.isEmpty) {
            return const Center(child: Text('Add a borrower first.'));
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
                      DropdownMenuItem(value: b.id, child: Text(b.name)),
                  ],
                  onChanged: old == null ? (v) => borrowerId = v : null,
                  validator: (v) =>
                      v == null ? 'Please choose a borrower' : null,
                ),
                gap,
                if (old != null) ...[
                  Text('Old balance: ${peso(old.balance)}',
                      style: const TextStyle(fontSize: 18)),
                  gap,
                  DropdownButtonFormField<bool>(
                    isExpanded: true,
                    decoration: deco('What about the old balance?'),
                    items: const [
                      DropdownMenuItem(
                          value: true,
                          child: Text('Deduct it from the new loan')),
                      DropdownMenuItem(
                          value: false,
                          child: Text('Do not deduct (pay separately)')),
                    ],
                    onChanged: (v) => setState(() => deduct = v),
                    validator: (v) => v == null ? 'Please choose one' : null,
                  ),
                  gap,
                ],
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: deco('Type of loan'),
                  items: const [
                    DropdownMenuItem(
                        value: 'Arawan', child: Text('Daily (Arawan)')),
                    DropdownMenuItem(
                        value: 'Emergency', child: Text('Emergency')),
                    DropdownMenuItem(value: 'Item', child: Text('Item')),
                  ],
                  onChanged: (v) => setState(() {
                    type = v!;
                    termText.text = monthly ? '1' : '30';
                  }),
                ),
                gap,
                if (type == 'Item') ...[
                  TextFormField(
                    controller: item,
                    decoration: deco('Item name', hint: 'Example: Bag'),
                    validator: (v) =>
                        v!.trim().isEmpty ? 'Please enter the item' : null,
                  ),
                  gap,
                ],
                TextFormField(
                  controller: amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [moneyInput],
                  decoration: deco(
                      type == 'Item' ? 'Item price' : 'Loan amount',
                      hint: '₱1 to ₱100,000'),
                  onChanged: (_) => setState(() {}),
                  validator: (_) {
                    if (principal < 100 || principal > 10000000) {
                      return 'Enter ₱1 to ₱100,000';
                    }
                    if (deduct == true && principal <= old!.balance) {
                      return 'Must be more than the old balance';
                    }
                    return null;
                  },
                ),
                gap,
                TextFormField(
                  controller: termText,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: deco(
                      monthly ? 'How many months?' : 'How many days?',
                      hint: '1 to $maxTerm'),
                  onChanged: (_) => setState(() {}),
                  validator: (_) => term < 1 || term > maxTerm
                      ? 'Enter 1 to $maxTerm'
                      : null,
                ),
                gap,
                if (principal > 0 && cash > 0 && term >= 1 && term <= maxTerm)
                  Text(summary, style: const TextStyle(fontSize: 18)),
                gap,
                FilledButton(onPressed: save, child: const Text('Save Loan')),
              ],
            ),
          );
        },
      ),
    );
  }
}