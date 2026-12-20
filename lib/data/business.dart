import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The business name comes from the lender's settings, not from the code.
final businessNameNotifier = ValueNotifier<String>('');

Future<void> loadBusinessName() async {
  final prefs = await SharedPreferences.getInstance();
  businessNameNotifier.value = prefs.getString('business_name') ?? '';
}

Future<void> saveBusinessName(String name) async {
  final clean = name.trim();
  businessNameNotifier.value = clean;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('business_name', clean);
}

Future<void> clearBusinessName() => saveBusinessName('');