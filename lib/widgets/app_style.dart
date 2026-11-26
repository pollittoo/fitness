import 'package:flutter/material.dart';

const Color kRed = Color(0xFFFFFFFF);
const Color kBlue = Color(0xFF27301E);

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

Color screenBg(BuildContext c) => const Color(0xFF27301E);

Color cardBg(BuildContext c) => const Color(0xFF27301E);

/// Tarjeta redondeada con borde azul.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Material(

      color: cardBg(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: kBlue, width: 1.5),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}