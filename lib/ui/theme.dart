import 'package:flutter/material.dart';

const bg = Color(0xFF080A18);
const violet = Color(0xFF7C5CFF);
const cyan = Color(0xFF22D3EE);
const mint = Color(0xFF34F5A4);
const amber = Color(0xFFFFC857);
const rose = Color(0xFFFF7A90);
const muted = Color(0xFF9AA3C7);

const brand = LinearGradient(
    colors: [violet, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);
const online = LinearGradient(
    colors: [mint, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);

ThemeData appTheme() => ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
          primary: cyan,
          secondary: violet,
          onPrimary: Color(0xFF06131F),
          surface: Color(0xFF12152B)),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF232849),
        contentTextStyle: TextStyle(color: Colors.white, height: 1.7),
      ),
    );

void toast(BuildContext c, String? message) {
  if (message == null || !c.mounted) return;
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(message)));
}

String size(num b) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

Color pingColor(int p) => p <= 0
    ? rose
    : p < 150
        ? mint
        : p < 350
            ? amber
            : rose;

/// Translucent card used everywhere.
class Glass extends StatelessWidget {
  const Glass(
      {super.key,
      required this.child,
      this.onTap,
      this.highlight = false,
      this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final bool highlight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: highlight
            ? brand
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.14),
                  Colors.white.withValues(alpha: 0.03),
                ],
              ),
      ),
      child: Material(
        color: highlight ? const Color(0xFF1A1D3C) : const Color(0xFF111429),
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class FlagBadge extends StatelessWidget {
  const FlagBadge(this.flag, {super.key});
  final String flag;

  @override
  Widget build(BuildContext context) => Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.07),
        ),
        child: flag.isEmpty
            ? const Icon(Icons.public, color: cyan)
            : Text(flag, style: const TextStyle(fontSize: 24)),
      );
}
