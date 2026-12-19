import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database.dart';
import '../widgets/common.dart';

class AddBorrowerScreen extends StatefulWidget {
  final Borrower? borrower;
  const AddBorrowerScreen({super.key, this.borrower});

  @override
  State<AddBorrowerScreen> createState() => _AddBorrowerScreenState();
}

class _AddBorrowerScreenState extends State<AddBorrowerScreen> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.borrower?.name);
  late final contact = TextEditingController(text: widget.borrower?.contact);
  late final address = TextEditingController(text: widget.borrower?.address);

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;

    final newName = name.text.trim();
    final old = widget.borrower;
    final all = await db.activeBorrowers();
    if (!mounted) return;
    if (all.any((b) =>
        b.id != old?.id && b.name.toLowerCase() == newName.toLowerCase())) {
      showMessage(context, 'This name is already saved.');
      return;
    }

    if (old == null) {
      await db.into(db.borrowers).insert(BorrowersCompanion.insert(
          name: newName,
          contact: contact.text,
          address: address.text.trim()));
    } else {
      await db.update(db.borrowers).replace(old.copyWith(
          name: newName,
          contact: contact.text,
          address: address.text.trim(),
          dirty: true));
    }
    if (!mounted) return;
    showMessage(context, 'Borrower saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(
          title: Text(
              widget.borrower == null ? 'Add Borrower' : 'Edit Borrower')),
      body: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r"[a-zA-ZñÑ .'-]")),
              ],
              decoration: deco('Full name', hint: 'Example: Juan Dela Cruz'),
              validator: (v) =>
                  v!.trim().length < 2 ? 'Please enter the full name' : null,
            ),
            gap,
            TextFormField(
              controller: contact,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration:
                  deco('Mobile number', hint: '11 digits, starts with 09'),
              validator: (v) => RegExp(r'^09\d{9}$').hasMatch(v!)
                  ? null
                  : 'Enter a valid number like 09171234567',
            ),
            gap,
            TextFormField(
              controller: address,
              decoration: deco('Address'),
              validator: (v) =>
                  v!.trim().isEmpty ? 'Please enter the address' : null,
            ),
            gap,
            FilledButton(onPressed: save, child: const Text('Save Borrower')),
          ],
        ),
      ),
    );
  }
}