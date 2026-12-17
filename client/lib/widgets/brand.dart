import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme.dart';

/// Éléments de marque « soŋayca » (docs/charte-graphique.md).

/// Emblème rond : case sonray en nattes, grenier en banco, zébu, mil, pirogue sur le fleuve.
class SonrayEmblem extends StatelessWidget {
  final double size;
  const SonrayEmblem({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/brand/emblem.svg',
    width: size,
    height: size,
    semanticsLabel: 'soŋayca',
  );
}

/// Mot « soŋayca » en Charis Mali, avec la mention « Gao senni firiji ».
class SonrayWordmark extends StatelessWidget {
  final double size;
  final bool onDark;
  final bool showTagline;
  final CrossAxisAlignment align;
  const SonrayWordmark({
    super.key,
    this.size = 32,
    this.onDark = false,
    this.showTagline = true,
    this.align = CrossAxisAlignment.start,
  });
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: align,
    children: [
      Text(
        'soŋayca',
        style: AppTheme.display(
          size,
          color: onDark ? Colors.white : AppColors.bancoDark,
        ).copyWith(height: 1.0),
      ),
      if (showTagline)
        Padding(
          padding: EdgeInsets.only(top: size * 0.12),
          child: Text(
            'GAO SENNI FIRIJI',
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontWeight: FontWeight.w600,
              fontSize: math.max(10, size * 0.28),
              letterSpacing: size * 0.04,
              color: onDark
                  ? Colors.white.withValues(alpha: 0.85)
                  : AppColors.fleuve,
            ),
          ),
        ),
    ],
  );
}

/// Logo complet : emblème + mot, horizontal (en-têtes) ou vertical (écrans d'accueil).
class SonrayLogo extends StatelessWidget {
  final double size;
  final bool vertical;
  final bool onDark;
  final bool showTagline;
  const SonrayLogo({
    super.key,
    this.size = 48,
    this.vertical = false,
    this.onDark = false,
    this.showTagline = true,
  });
  @override
  Widget build(BuildContext context) {
    final emblem = SonrayEmblem(size: size);
    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          emblem,
          SizedBox(height: size * 0.12),
          SonrayWordmark(
            size: size * 0.42,
            onDark: onDark,
            showTagline: showTagline,
            align: CrossAxisAlignment.center,
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        emblem,
        SizedBox(width: size * 0.22),
        Flexible(
          child: SonrayWordmark(
            size: size * 0.5,
            onDark: onDark,
            showTagline: showTagline,
          ),
        ),
      ],
    );
  }
}

/// Frise de nattes tressées : chevrons alternés banco / mil, ponctués de grains de mil.
/// Sert de séparateur décoratif (bas d'en-tête, haut de pied de page).
class SonrayFrieze extends StatelessWidget {
  final double height;
  final Color? primary;
  final Color? secondary;
  const SonrayFrieze({
    super.key,
    this.height = 10,
    this.primary,
    this.secondary,
  });
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _FriezePainter(
          primary ?? AppColors.banco,
          secondary ?? AppColors.mil,
        ),
      ),
    ),
  );
}

class _FriezePainter extends CustomPainter {
  final Color a;
  final Color b;
  _FriezePainter(this.a, this.b);
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = h * 1.6;
    final pa = Paint()..color = a;
    final pb = Paint()..color = b;
    var i = 0;
    for (double x = 0; x < size.width + w; x += w, i++) {
      final up = Path()
        ..moveTo(x, h)
        ..lineTo(x + w / 2, 0)
        ..lineTo(x + w, h)
        ..close();
      canvas.drawPath(up, i.isEven ? pa : pb);
      if (i.isOdd) {
        canvas.drawCircle(Offset(x, h * 0.28), h * 0.14, pa);
      }
    }
  }

  @override
  bool shouldRepaint(_FriezePainter old) => old.a != a || old.b != b;
}

/// Motif de fond : cercles concentriques (cases rondes, soleil) et grains, en filigrane.
/// À poser derrière un en-tête en dégradé (couleur claire translucide).
class SonrayMotif extends StatelessWidget {
  final Widget? child;
  final Color color;
  final Alignment anchor;
  const SonrayMotif({
    super.key,
    this.child,
    this.color = const Color(0x24FFFFFF),
    this.anchor = Alignment.topRight,
  });
  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(painter: _MotifPainter(color, anchor), child: child),
  );
}

class _MotifPainter extends CustomPainter {
  final Color color;
  final Alignment anchor;
  _MotifPainter(this.color, this.anchor);
  @override
  void paint(Canvas canvas, Size size) {
    final c = anchor.alongSize(size);
    final r0 = math.max(size.shortestSide * 0.35, 40.0);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, r0 * 0.06);
    for (var k = 1; k <= 3; k++) {
      canvas.drawCircle(c, r0 * k * 0.55, stroke);
    }
    final dot = Paint()..color = color;
    final ring = r0 * 2.0;
    for (var k = 0; k < 28; k++) {
      final t = k * 2 * math.pi / 28;
      canvas.drawCircle(
        c + Offset(math.cos(t), math.sin(t)) * ring,
        stroke.strokeWidth * 0.8,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_MotifPainter old) =>
      old.color != color || old.anchor != anchor;
}
