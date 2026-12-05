import 'package:flutter/material.dart';

import '../i18n.dart';

const violet = Color(0xFF7C5CFF);
const cyan = Color(0xFF22D3EE);
const mint = Color(0xFF34F5A4);
const blue = Color(0xFF2F6BFF);

const brand = LinearGradient(
    colors: [violet, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);
const online = LinearGradient(
    colors: [mint, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);
const sky = LinearGradient(
    colors: [blue, Color(0xFF58A6FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);
const grass = LinearGradient(
    colors: [Color(0xFF0FAE74), Color(0xFF34D399)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);

/// Colors that differ between the dark and light look.
extension Palette on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get muted =>
      isDark ? const Color(0xFF9AA3C7) : const Color(0xFF5B6480);
  Color get accent => isDark ? cyan : blue;
  Color get good => isDark ? mint : const Color(0xFF087F55);
  Color get warn =>
      isDark ? const Color(0xFFFFC857) : const Color(0xFF9A6200);
  Color get bad => isDark ? const Color(0xFFFF7A90) : const Color(0xFFC62842);
  Color get soft => isDark
      ? Colors.white.withValues(alpha: 0.07)
      : const Color(0xFFEDF1FB);

  Color pingColor(int p) => p <= 0
      ? bad
      : p < 150
          ? good
          : p < 350
              ? warn
              : bad;
}

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF080A18) : const Color(0xFFF3F6FD);
  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: dark ? violet : blue,
      brightness: brightness,
      primary: dark ? cyan : blue,
      onPrimary: dark ? const Color(0xFF06131F) : Colors.white,
      surface: dark ? const Color(0xFF12152B) : Colors.white,
    ),
    appBarTheme: AppBarTheme(backgroundColor: bg, scrolledUnderElevation: 0),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF232849),
      contentTextStyle: TextStyle(color: Colors.white, height: 1.7),
    ),
  );
}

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

Future<bool> confirm(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question, style: const TextStyle(height: 1.8)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('မလုပ်ပါ', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('လုပ်မယ်', 'OK'))),
        ],
      ),
    ) ??
    false;

/// Dialog with text fields. Returns the values, or null when cancelled.
Future<List<String>?> askText(
    BuildContext context, String title, List<(String, String)> fields) {
  final inputs = [for (final f in fields) TextEditingController(text: f.$2)];
  return showDialog<List<String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 18, height: 1.8)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: inputs[i],
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                      labelText: fields[i].$1,
                      border: const OutlineInputBorder()),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr('မလုပ်ပါ', 'Cancel'))),
        TextButton(
            onPressed: () =>
                Navigator.pop(c, [for (final t in inputs) t.text.trim()]),
            child: Text(tr('သိမ်းမယ်', 'Save'))),
      ],
    ),
  );
}

/// Card used everywhere: translucent in dark mode, white with shadow in light.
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
    final dark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: highlight
            ? (dark ? brand : sky)
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [
                        Colors.white.withValues(alpha: 0.14),
                        Colors.white.withValues(alpha: 0.03),
                      ]
                    : [Colors.white, Colors.white],
              ),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF3550A0).withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: dark
            ? (highlight ? const Color(0xFF1A1D3C) : const Color(0xFF111429))
            : (highlight ? const Color(0xFFEFF4FF) : Colors.white),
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
        decoration:
            BoxDecoration(shape: BoxShape.circle, color: context.soft),
        child: flag.isEmpty
            ? Icon(Icons.public, color: context.accent)
            : Text(flag, style: const TextStyle(fontSize: 24)),
      );
}
