import 'package:flutter/material.dart';

// Peso with thousands separators, e.g. ₱1,250,000.00
String money(int centavos) {
  final neg = centavos < 0;
  final v = centavos.abs();
  final whole = (v ~/ 100)
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final cents = (v % 100).toString().padLeft(2, '0');
  return '${neg ? '-' : ''}₱$whole.$cents';
}

// Short form for chart axes, e.g. 1.5k, 2.0M
String compactPeso(double pesos) {
  if (pesos >= 1000000) return '${(pesos / 1000000).toStringAsFixed(1)}M';
  if (pesos >= 10000) return '${(pesos / 1000).toStringAsFixed(0)}k';
  if (pesos >= 1000) return '${(pesos / 1000).toStringAsFixed(1)}k';
  return pesos.toStringAsFixed(0);
}

Color statusColor(BuildContext context, String status) => switch (status) {
      'Overdue' => const Color(0xFFDC2626),
      'Active' => Theme.of(context).colorScheme.primary,
      _ => Theme.of(context).colorScheme.outline,
    };

Color typeColor(String type) => switch (type) {
      'Arawan' => const Color(0xFF16A34A),
      'Emergency' => const Color(0xFFF59E0B),
      'Item' => const Color(0xFF0EA5E9),
      _ => const Color(0xFF64748B),
    };

class QlSection extends StatelessWidget {
  const QlSection(this.title, {super.key, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
          if (onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel ?? 'See all')),
        ],
      ),
    );
  }
}

class QlMetric extends StatelessWidget {
  const QlMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.sub,
    this.color,
  });
  final String label;
  final String value;
  final IconData icon;
  final String? sub;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: c.withValues(alpha: 0.12),
                  child: Icon(icon, size: 18, color: c),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(label, style: text.labelMedium, maxLines: 2)),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            ),
            if (sub != null) Text(sub!, style: text.labelSmall),
          ],
        ),
      ),
    );
  }
}