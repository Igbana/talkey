import 'dart:math';

import 'package:flutter/material.dart';

import 'mesh_service.dart';

/// Nearby Connections gives no distance/bearing, so each peer gets a stable
/// position derived from its id. Presence is real; placement is cosmetic.
Offset peerOffset(Peer p, Size size) {
  final h = int.tryParse(p.uid.padRight(8, '0').substring(0, 8), radix: 16) ?? 0;
  final angle = (h % 360) * pi / 180;
  final radius = 0.35 + ((h ~/ 360) % 55) / 100; // 0.35 .. 0.89
  final c = size.center(Offset.zero);
  final r = size.shortestSide / 2 - 28;
  return c + Offset(cos(angle), sin(angle)) * r * radius;
}

class RadarView extends StatefulWidget {
  final List<Peer> peers;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  const RadarView({
    super.key,
    required this.peers,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  State<RadarView> createState() => _RadarViewState();
}

class _RadarViewState extends State<RadarView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      return GestureDetector(
        onTapUp: (d) {
          String? hit;
          var best = 34.0;
          for (final p in widget.peers) {
            final dist = (peerOffset(p, size) - d.localPosition).distance;
            if (dist < best) {
              best = dist;
              hit = p.id;
            }
          }
          widget.onSelect(hit == widget.selectedId ? null : hit);
        },
        child: AnimatedBuilder(
          animation: _ctl,
          builder: (_, __) => CustomPaint(
            size: size,
            painter: _RadarPainter(
                widget.peers, widget.selectedId, _ctl.value),
          ),
        ),
      );
    });
  }
}

class _RadarPainter extends CustomPainter {
  final List<Peer> peers;
  final String? selectedId;
  final double t;
  _RadarPainter(this.peers, this.selectedId, this.t);

  static const green = Color(0xFF00FF9C);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.shortestSide / 2 - 8;

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = green.withValues(alpha: .25);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(c, R * i / 4, ring);
    }
    canvas.drawLine(c - Offset(R, 0), c + Offset(R, 0), ring);
    canvas.drawLine(c - Offset(0, R), c + Offset(0, R), ring);

    // sweep
    final sweep = Paint()
      ..shader = SweepGradient(
        colors: [green.withValues(alpha: 0), green.withValues(alpha: .45)],
        stops: const [.75, 1],
        transform: GradientRotation(t * 2 * pi - pi / 2),
      ).createShader(Rect.fromCircle(center: c, radius: R));
    canvas.drawCircle(c, R, sweep);

    // me
    canvas.drawCircle(c, 6, Paint()..color = Colors.white);

    for (final p in peers) {
      final o = peerOffset(p, size);
      final color = p.connected ? green : Colors.white38;
      if (p.talking) {
        final pulse = 14 + 14 * ((t * 4) % 1);
        canvas.drawCircle(
            o,
            pulse,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = Colors.orangeAccent.withValues(alpha: 1 - (pulse - 14) / 14));
      }
      if (p.id == selectedId) {
        canvas.drawCircle(
            o,
            16,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = Colors.cyanAccent);
      }
      canvas.drawCircle(o, 7, Paint()..color = color);

      final tp = TextPainter(
        text: TextSpan(
            text: p.name,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o + Offset(-tp.width / 2, 10));
    }
  }

  @override
  bool shouldRepaint(_) => true;
}
