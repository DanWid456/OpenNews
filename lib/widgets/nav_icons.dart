import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Eigenständiges Einstellungs-Icon im OpenNews-Stil: greift die runde Form
/// und die abgerundeten Balken des App-Logos auf, mit klarem Kontur- und
/// Füllzustand für die Navigationsleiste.
class OpenNewsSettingsIcon extends StatelessWidget {
  final bool selected;
  final double? size;

  const OpenNewsSettingsIcon({super.key, this.selected = false, this.size});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final color = theme.color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _SettingsIconPainter(color: color, selected: selected),
      ),
    );
  }
}

class _SettingsIconPainter extends CustomPainter {
  final Color color;
  final bool selected;

  const _SettingsIconPainter({required this.color, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    if (selected) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
      final fill = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawCircle(const Offset(12, 12), 10.2, fill);

      final clearStroke = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      final clearFill = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      canvas.drawLine(const Offset(7.2, 9.0), const Offset(16.8, 9.0), clearStroke);
      canvas.drawCircle(const Offset(14.2, 9.0), 2.15, clearFill);

      canvas.drawLine(const Offset(7.2, 15.0), const Offset(16.8, 15.0), clearStroke);
      canvas.drawCircle(const Offset(9.8, 15.0), 2.15, clearFill);
      canvas.restore();
    } else {
      final ring = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.85
        ..isAntiAlias = true;
      final track = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      final knob = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      canvas.drawCircle(const Offset(12, 12), 9.4, ring);

      canvas.drawLine(const Offset(7.4, 9.0), const Offset(16.6, 9.0), track);
      canvas.drawCircle(const Offset(14.2, 9.0), 2.0, knob);

      canvas.drawLine(const Offset(7.4, 15.0), const Offset(16.6, 15.0), track);
      canvas.drawCircle(const Offset(9.8, 15.0), 2.0, knob);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SettingsIconPainter old) =>
      old.color != color || old.selected != selected;
}

/// Quellen-Icon (RSS) mit abgestimmtem Kontur- und Füllzustand passend zu den
/// übrigen Navigations-Icons.
class OpenNewsSourcesIcon extends StatelessWidget {
  final bool selected;
  final double? size;

  const OpenNewsSourcesIcon({super.key, this.selected = false, this.size});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final color = theme.color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _SourcesIconPainter(color: color, selected: selected),
      ),
    );
  }
}

class _SourcesIconPainter extends CustomPainter {
  final Color color;
  final bool selected;

  const _SourcesIconPainter({required this.color, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    if (selected) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
      final fill = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawRRect(
        RRect.fromLTRBR(2.6, 2.6, 21.4, 21.4, const Radius.circular(5.5)),
        fill,
      );

      final clearStroke = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.85
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      final clearFill = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      const origin = Offset(7.4, 16.6);
      canvas.drawCircle(origin, 1.55, clearFill);
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: 5.0),
        -math.pi / 2,
        math.pi / 2,
        false,
        clearStroke,
      );
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: 9.2),
        -math.pi / 2,
        math.pi / 2,
        false,
        clearStroke,
      );
      canvas.restore();
    } else {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      final dot = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      const origin = Offset(6.2, 17.8);
      canvas.drawCircle(origin, 1.9, dot);
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: 6.2),
        -math.pi / 2,
        math.pi / 2,
        false,
        stroke,
      );
      canvas.drawArc(
        Rect.fromCircle(center: origin, radius: 11.4),
        -math.pi / 2,
        math.pi / 2,
        false,
        stroke,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SourcesIconPainter old) =>
      old.color != color || old.selected != selected;
}
