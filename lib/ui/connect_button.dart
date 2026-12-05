import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n.dart';
import 'theme.dart';

class ConnectButton extends StatefulWidget {
  const ConnectButton(
      {super.key, required this.on, required this.busy, required this.onTap});
  final bool on, busy;
  final VoidCallback onTap;

  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin =
      AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ConnectButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.on || widget.busy) {
      if (!spin.isAnimating) spin.repeat();
    } else {
      spin.stop();
    }
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.on;
    return Semantics(
      button: true,
      label: tr('ချိတ်ဆက် / ဖြုတ်', 'Connect or disconnect'),
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: 250,
          height: 250,
          child: AnimatedBuilder(
            animation: spin,
            builder: (context, child) => CustomPaint(
              painter: _Ring(spin.value, on, widget.busy, context.isDark),
              child: child,
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 164,
                height: 164,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: context.isDark
                      ? (on ? online : brand)
                      : (on ? grass : sky),
                  border: context.isDark
                      ? null
                      : Border.all(color: Colors.white, width: 8),
                  boxShadow: [
                    BoxShadow(
                      color: (context.isDark
                              ? (on ? mint : violet)
                              : (on ? const Color(0xFF0FAE74) : blue))
                          .withValues(alpha: context.isDark ? 0.55 : 0.35),
                      blurRadius: on ? 60 : 38,
                      spreadRadius: on ? 6 : 0,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.power_settings_new_rounded,
                        size: 62,
                        color: on && context.isDark
                            ? const Color(0xFF04231A)
                            : Colors.white),
                    const SizedBox(height: 4),
                    Text(
                      widget.busy
                          ? '• • •'
                          : on
                              ? 'STOP'
                              : 'START',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: on && context.isDark
                            ? const Color(0xFF04231A)
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.t, this.on, this.busy, this.dark);
  final double t;
  final bool on, busy, dark;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - 6;
    final color = on
        ? (dark ? mint : const Color(0xFF0FAE74))
        : (dark ? cyan : blue);

    // Tick marks around the button.
    final tick = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi;
      final lit = (on || busy) && ((i / 60 - t) % 1) > 0.75;
      tick.color = lit
          ? color
          : (dark ? Colors.white : blue).withValues(alpha: on ? 0.22 : 0.14);
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r - 8), c + d * r, tick);
    }

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: on || busy ? 0.9 : 0.25);
    final rect = Rect.fromCircle(center: c, radius: r - 22);
    final start = t * 2 * math.pi;
    canvas.drawArc(rect, start, math.pi * 0.6, false, arc);
    canvas.drawArc(rect, start + math.pi, math.pi * 0.6, false, arc);
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.t != t || old.on != on || old.busy != busy || old.dark != dark;
}
