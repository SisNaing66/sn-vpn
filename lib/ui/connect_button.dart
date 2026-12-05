import 'dart:math' as math;

import 'package:flutter/material.dart';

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
      label: 'ချိတ်ဆက် / ဖြုတ်',
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: 250,
          height: 250,
          child: AnimatedBuilder(
            animation: spin,
            builder: (context, child) => CustomPaint(
              painter: _Ring(spin.value, on, widget.busy),
              child: child,
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 164,
                height: 164,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: on ? online : brand,
                  boxShadow: [
                    BoxShadow(
                      color: (on ? mint : violet).withValues(alpha: 0.55),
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
                        color: on ? const Color(0xFF04231A) : Colors.white),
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
                        color: on ? const Color(0xFF04231A) : Colors.white,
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
  _Ring(this.t, this.on, this.busy);
  final double t;
  final bool on, busy;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - 6;
    final color = on ? mint : cyan;

    // Tick marks around the button.
    final tick = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi;
      final lit = (on || busy) && ((i / 60 - t) % 1) > 0.75;
      tick.color =
          lit ? color : Colors.white.withValues(alpha: on ? 0.22 : 0.1);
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
      old.t != t || old.on != on || old.busy != busy;
}
