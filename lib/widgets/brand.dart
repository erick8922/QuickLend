import 'package:flutter/material.dart';
import '../data/business.dart';
import '../theme.dart';

const appName = 'QuickLend';
const tagline = 'Lending Made Easy';

// Name of this lender's business (empty until the first login).
String get businessName => businessNameNotifier.value;

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 150});
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark ? 'assets/images/logo_dark.png' : 'assets/images/logo_light.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: appName,
    );
  }
}

// Logo, business name and tagline shown at the top of the Home screens.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.logoHeight = 110});
  final double logoHeight;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          BrandLogo(height: logoHeight),
          const SizedBox(height: 4),
          ValueListenableBuilder<String>(
            valueListenable: businessNameNotifier,
            builder: (_, name, _) => name.isEmpty
                ? const SizedBox.shrink()
                : Text(
                    name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: color,
                    ),
                  ),
          ),
          const Text(
            tagline,
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}

// One tap switches between light and dark mode.
class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return IconButton(
      icon: Icon(dark ? Icons.light_mode : Icons.dark_mode),
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: () => setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
    );
  }
}