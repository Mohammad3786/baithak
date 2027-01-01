import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../theme/baithak_theme.dart';

/// Color + shape token renderer for colorblind accessibility.
class TokenGlyph extends StatelessWidget {
  const TokenGlyph({
    super.key,
    required this.color,
    required this.shape,
    this.size = 20,
    this.highlight = false,
  });

  final Color color;
  final TokenShape shape;
  final double size;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _TokenGlyphPainter(
        color: color,
        shape: shape,
        ringColor: highlight ? context.bc.ink : Colors.white.withValues(alpha: 0.78),
        highlight: highlight,
      ),
    );
  }
}

class _TokenGlyphPainter extends CustomPainter {
  const _TokenGlyphPainter({
    required this.color,
    required this.shape,
    required this.ringColor,
    required this.highlight,
  });

  final Color color;
  final TokenShape shape;
  final Color ringColor;
  final bool highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;

    if (highlight) {
      canvas.drawCircle(
        c,
        size.width * 0.49,
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
    }

    final path = _shapePath(shape, c, r);
    // Soft grounded shadow.
    canvas.drawPath(
      path.shift(const Offset(0, 1.4)),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );
    // Solid body with subtle warm top gradient.
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, 0.2)!,
            color,
            Color.lerp(color, Colors.black, 0.14)!,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Subtle crisp border for contrast on ivory or dark wood.
    canvas.drawPath(
      path,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 1.8 : 1.15,
    );
    // Tiny center emblem reinforcing shape clarity.
    final inner = _shapePath(shape, c, r * 0.32);
    canvas.drawPath(
      inner,
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );
  }

  static Path _shapePath(TokenShape shape, Offset c, double r) {
    final path = Path();
    switch (shape) {
      case TokenShape.circle:
        path.addOval(Rect.fromCircle(center: c, radius: r));
      case TokenShape.diamond:
        path
          ..moveTo(c.dx, c.dy - r * 1.06)
          ..lineTo(c.dx + r * 1.02, c.dy)
          ..lineTo(c.dx, c.dy + r * 1.06)
          ..lineTo(c.dx - r * 1.02, c.dy)
          ..close();
      case TokenShape.triangle:
        path
          ..moveTo(c.dx, c.dy - r * 1.02)
          ..lineTo(c.dx + r * 0.98, c.dy + r * 0.78)
          ..lineTo(c.dx - r * 0.98, c.dy + r * 0.78)
          ..close();
      case TokenShape.square:
        path.addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: r * 1.72, height: r * 1.72),
          Radius.circular(r * 0.28),
        ));
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _TokenGlyphPainter old) =>
      old.color != color ||
      old.shape != shape ||
      old.highlight != highlight ||
      old.ringColor != ringColor;
}

/// Sculpted tactile die with ivory body, recessed ink pips, and gentle spin.
class TactileDie extends StatelessWidget {
  const TactileDie({
    super.key,
    required this.value,
    this.size = 56,
    this.rolling = false,
    this.enabled = true,
    this.accentColor,
    this.onTap,
  });

  final int value;
  final double size;
  final bool rolling;
  final bool enabled;
  final Color? accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final pipColor = accentColor ?? c.ink;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: enabled
                ? [const Color(0xFFFFFDF9), const Color(0xFFECE4D6)]
                : [c.surfaceMuted, c.surfaceMuted],
          ),
          border: Border.all(
            color: enabled ? (accentColor ?? c.border) : c.border,
            width: enabled ? 1.5 : 1,
          ),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : const [],
        ),
        child: CustomPaint(
          painter: _DiePipsPainter(
            value: value.clamp(1, 6),
            color: enabled ? pipColor : c.inkFaint,
          ),
        ),
      ),
    );
  }
}

class _DiePipsPainter extends CustomPainter {
  const _DiePipsPainter({required this.value, required this.color});

  final int value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final r = size.width * 0.088;
    const lo = 0.27;
    const mid = 0.50;
    const hi = 0.73;

    final pts = switch (value) {
      1 => [(mid, mid)],
      2 => [(lo, lo), (hi, hi)],
      3 => [(lo, lo), (mid, mid), (hi, hi)],
      4 => [(lo, lo), (hi, lo), (lo, hi), (hi, hi)],
      5 => [(lo, lo), (hi, lo), (mid, mid), (lo, hi), (hi, hi)],
      _ => [(lo, lo), (hi, lo), (lo, mid), (hi, mid), (lo, hi), (hi, hi)],
    };

    for (final p in pts) {
      canvas.drawCircle(
        Offset(size.width * p.$1, size.height * p.$2),
        r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiePipsPainter old) =>
      old.value != value || old.color != color;
}

/// Bespoke miniature board art rendered on each Home screen game card.
class GameBoardPreview extends StatelessWidget {
  const GameBoardPreview({
    super.key,
    required this.game,
    this.height = 128,
  });

  final GameId game;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _BoardPreviewPainter(game: game, colors: c),
        ),
      ),
    );
  }
}

class _BoardPreviewPainter extends CustomPainter {
  const _BoardPreviewPainter({required this.game, required this.colors});

  final GameId game;
  final BaithakColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    switch (game) {
      case GameId.ludo:
        _paintLudo(canvas, size);
      case GameId.carrom:
        _paintCarrom(canvas, size);
      case GameId.chess:
        _paintChess(canvas, size);
      case GameId.snakesLadders:
        _paintSnakes(canvas, size);
    }
  }

  void _paintLudo(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.boardWarm);
    final side = min(size.width, size.height) * 0.88;
    final ox = (size.width - side) / 2;
    final oy = (size.height - side) / 2;
    final rect = Rect.fromLTWH(ox, oy, side, side);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()..color = colors.boardIvory,
    );

    final cell = side / 15;
    void yard(int col, int row, Color colr) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(ox + col * cell, oy + row * cell, cell * 6, cell * 6),
          const Radius.circular(5),
        ),
        Paint()..color = colr.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        Offset(ox + (col + 3) * cell, oy + (row + 3) * cell),
        cell * 1.4,
        Paint()..color = colr,
      );
    }

    yard(0, 0, colors.sage);
    yard(9, 0, colors.ochre);
    yard(0, 9, colors.accent);
    yard(9, 9, colors.slate);

    // Home lanes
    canvas.drawRect(
      Rect.fromLTWH(ox + 7 * cell, oy + 9 * cell, cell, cell * 5),
      Paint()..color = colors.accent.withValues(alpha: 0.5),
    );
    canvas.drawRect(
      Rect.fromLTWH(ox + 7 * cell, oy + 1 * cell, cell, cell * 5),
      Paint()..color = colors.ochre.withValues(alpha: 0.5),
    );
    canvas.drawRect(
      Rect.fromLTWH(ox + 1 * cell, oy + 7 * cell, cell * 5, cell),
      Paint()..color = colors.sage.withValues(alpha: 0.5),
    );
    canvas.drawRect(
      Rect.fromLTWH(ox + 9 * cell, oy + 7 * cell, cell * 5, cell),
      Paint()..color = colors.slate.withValues(alpha: 0.5),
    );

    // Center diamond
    final center = Rect.fromLTWH(ox + 6 * cell, oy + 6 * cell, cell * 3, cell * 3);
    canvas.drawRect(center, Paint()..color = colors.woodDark.withValues(alpha: 0.14));
    final mid = center.center;
    void tri(Offset a, Offset b, Color colr) {
      final p = Path()
        ..moveTo(mid.dx, mid.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(p, Paint()..color = colr);
    }

    tri(center.bottomLeft, center.bottomRight, colors.accent);
    tri(center.topLeft, center.bottomLeft, colors.sage);
    tri(center.topLeft, center.topRight, colors.ochre);
    tri(center.topRight, center.bottomRight, colors.slate);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()
        ..color = colors.woodMid.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _paintCarrom(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.woodDark);
    final side = min(size.width, size.height) * 0.88;
    final ox = (size.width - side) / 2;
    final oy = (size.height - side) / 2;
    final rect = Rect.fromLTWH(ox, oy, side, side);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.boardIvory, colors.woodLight.withValues(alpha: 0.8)],
        ).createShader(rect),
    );

    // Subtle corner pockets
    final pr = side * 0.075;
    for (final pt in [
      Offset(ox + pr * 1.15, oy + pr * 1.15),
      Offset(ox + side - pr * 1.15, oy + pr * 1.15),
      Offset(ox + pr * 1.15, oy + side - pr * 1.15),
      Offset(ox + side - pr * 1.15, oy + side - pr * 1.15),
    ]) {
      canvas.drawCircle(pt, pr, Paint()..color = const Color(0xFF1F1813));
    }

    // Delicate baseline lines and terracotta circles
    final bLine = Paint()
      ..color = colors.woodDark.withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (final by in [oy + side * 0.16, oy + side * 0.84]) {
      canvas.drawLine(Offset(ox + side * 0.24, by - 3), Offset(ox + side * 0.76, by - 3), bLine);
      canvas.drawLine(Offset(ox + side * 0.24, by + 3), Offset(ox + side * 0.76, by + 3), bLine);
      canvas.drawCircle(Offset(ox + side * 0.24, by), 3.0, Paint()..color = colors.accent.withValues(alpha: 0.8));
      canvas.drawCircle(Offset(ox + side * 0.76, by), 3.0, Paint()..color = colors.accent.withValues(alpha: 0.8));
    }

    // Center mandala ring
    final c = rect.center;
    canvas.drawCircle(
      c,
      side * 0.26,
      Paint()
        ..color = colors.accent.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      c,
      side * 0.21,
      Paint()
        ..color = colors.woodDark.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Mini coin cluster
    final cr = side * 0.055;
    canvas.drawCircle(c, cr, Paint()..color = colors.accent);
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3;
      canvas.drawCircle(
        Offset(c.dx + cos(a) * cr * 2.15, c.dy + sin(a) * cr * 2.15),
        cr,
        Paint()..color = i.isEven ? const Color(0xFFF6EFE0) : const Color(0xFF2E2621),
      );
      canvas.drawCircle(
        Offset(c.dx + cos(a) * cr * 2.15, c.dy + sin(a) * cr * 2.15),
        cr,
        Paint()
          ..color = colors.woodDark.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }

    // Striker sitting on baseline
    final sPos = Offset(c.dx + side * 0.08, oy + side * 0.84);
    canvas.drawCircle(sPos, cr * 1.25, Paint()..color = colors.ochre);
    canvas.drawCircle(
      sPos,
      cr * 0.65,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _paintChess(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.woodDark);
    final sq = min(size.width, size.height) / 5.2;
    final cols = (size.width / sq).ceil() + 1;
    final rows = (size.height / sq).ceil() + 1;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final light = (r + c).isEven;
        canvas.drawRect(
          Rect.fromLTWH(c * sq, r * sq, sq, sq),
          Paint()
            ..color = light ? colors.boardIvory : colors.woodMid.withValues(alpha: 0.85),
        );
      }
    }

    // Minimalist geometric editorial pieces (King & Knight silhouettes)
    final center = Offset(size.width * 0.5, size.height * 0.52);
    // Warm scrim for clean contrast
    canvas.drawCircle(
      center,
      min(size.width, size.height) * 0.34,
      Paint()..color = colors.woodDark.withValues(alpha: 0.16),
    );
    _drawMiniKing(canvas, Offset(center.dx - sq * 0.55, center.dy + sq * 0.05), sq * 0.72,
        const Color(0xFFFAF5EC), colors.woodDark);
    _drawMiniKing(canvas, Offset(center.dx + sq * 0.65, center.dy - sq * 0.05), sq * 0.72,
        const Color(0xFF28201B), colors.woodLight);
  }

  void _drawMiniKing(
      Canvas canvas, Offset c, double s, Color fill, Color stroke) {
    final p = Path()
      ..moveTo(c.dx - s * 0.34, c.dy + s * 0.42)
      ..lineTo(c.dx + s * 0.34, c.dy + s * 0.42)
      ..lineTo(c.dx + s * 0.24, c.dy - s * 0.06)
      ..lineTo(c.dx - s * 0.24, c.dy - s * 0.06)
      ..close();
    canvas.drawPath(p, Paint()..color = fill);
    canvas.drawPath(
      p,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(Offset(c.dx, c.dy - s * 0.14), s * 0.17, Paint()..color = fill);
    canvas.drawCircle(
      Offset(c.dx, c.dy - s * 0.14),
      s * 0.17,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Cross
    final crossPaint = Paint()
      ..color = stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(c.dx, c.dy - s * 0.48), Offset(c.dx, c.dy - s * 0.28), crossPaint);
    canvas.drawLine(Offset(c.dx - s * 0.1, c.dy - s * 0.4), Offset(c.dx + s * 0.1, c.dy - s * 0.4), crossPaint);
  }

  void _paintSnakes(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.boardWarm);
    const cols = 7;
    const rows = 4;
    final cw = size.width / cols;
    final ch = size.height / rows;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        canvas.drawRect(
          Rect.fromLTWH(c * cw, r * ch, cw, ch),
          Paint()
            ..color = (r + c).isEven
                ? colors.boardIvory
                : colors.boardWarm.withValues(alpha: 0.9),
        );
        canvas.drawRect(
          Rect.fromLTWH(c * cw, r * ch, cw, ch),
          Paint()
            ..color = colors.border.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7,
        );
      }
    }

    // Wooden ladder climbing bottom-left to top-center
    final lx1 = size.width * 0.22;
    final ly1 = size.height * 0.85;
    final lx2 = size.width * 0.40;
    final ly2 = size.height * 0.18;
    final rail = Paint()
      ..color = colors.woodMid
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(lx1 - 8, ly1), Offset(lx2 - 8, ly2), rail);
    canvas.drawLine(Offset(lx1 + 8, ly1), Offset(lx2 + 8, ly2), rail);
    for (var i = 1; i <= 5; i++) {
      final t = i / 6;
      final rx = lx1 + (lx2 - lx1) * t;
      final ry = ly1 + (ly2 - ly1) * t;
      canvas.drawLine(
        Offset(rx - 8, ry),
        Offset(rx + 8, ry),
        Paint()
          ..color = colors.woodDark
          ..strokeWidth = 2.0,
      );
    }

    // Graceful terracotta snake curving down right side
    final sp = Path()
      ..moveTo(size.width * 0.64, size.height * 0.16)
      ..cubicTo(
        size.width * 0.82,
        size.height * 0.34,
        size.width * 0.56,
        size.height * 0.54,
        size.width * 0.76,
        size.height * 0.86,
      );
    canvas.drawPath(
      sp,
      Paint()
        ..color = colors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      sp,
      Paint()
        ..color = colors.ochre.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(size.width * 0.64, size.height * 0.16),
      6.5,
      Paint()..color = colors.accent,
    );
    canvas.drawCircle(
      Offset(size.width * 0.62, size.height * 0.145),
      1.6,
      Paint()..color = colors.boardIvory,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardPreviewPainter old) =>
      old.game != game || old.colors != colors;
}

/// Calm quiet status chip shown in game headers ("Saved", "Computer", etc.).
class QuietChip extends StatelessWidget {
  const QuietChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    final fg = color ?? c.inkMuted;
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: context.bt.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: child,
    );
  }
}

/// Serene end-of-match overlay card.
class OutcomeCard extends StatelessWidget {
  const OutcomeCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.playAgainLabel,
    required this.homeLabel,
    required this.onPlayAgain,
    required this.onHome,
  });

  final String title;
  final String subtitle;
  final String playAgainLabel;
  final String homeLabel;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_outlined, size: 32, color: c.accent),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.bt.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: context.bt.bodyMedium,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onHome,
                  child: Text(homeLabel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: onPlayAgain,
                  child: Text(playAgainLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
