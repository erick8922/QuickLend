import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

InputDecoration deco(String label, {String? hint, IconData? icon}) =>
    InputDecoration(
      labelText: label,
      helperText: hint,
      prefixIcon: icon == null ? null : Icon(icon),
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );

final moneyInput = TextInputFormatter.withFunction((old, next) =>
    RegExp(r'^\d{0,6}(\.\d{0,2})?$').hasMatch(next.text) ? next : old);

int toCentavos(String text) => ((double.tryParse(text) ?? 0) * 100).round();

String formatDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirm(
    BuildContext context, String title, String message, String action) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return yes ?? false;
}