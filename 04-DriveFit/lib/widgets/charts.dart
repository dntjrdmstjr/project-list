import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';

/// AI 평가 점수용 원형 게이지 (0~100). 처음 표시될 때 채워지는 애니메이션.
class ScoreRing extends StatelessWidget {
  final int score;
  final double size;
  final String caption;
  final double stroke;
  const ScoreRing({super.key, required this.score, this.size = 120, this.caption = '점', this.stroke = 0});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: score.clamp(0, 100).toDouble()),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => CustomPaint(
            painter: _RingPainter(v / 100, AppColors.scoreColor(score), stroke > 0 ? stroke : size * 0.09),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${v.round()}',
                    style: TextStyle(
                      fontSize: size * 0.3,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.05,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
                if (caption.isNotEmpty && size >= 60)
                  Text(caption, style: TextStyle(fontSize: size * 0.1, color: AppColors.muted)),
              ]),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double frac;
  final Color color;
  final double stroke;
  _RingPainter(this.frac, this.color, this.stroke);

  @override
  void paint(Canvas c, Size s) {
    final rect = Rect.fromCircle(center: s.center(Offset.zero), radius: s.shortestSide / 2 - stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    c.drawArc(rect, 0, 2 * pi, false, p..color = Colors.white10);
    if (frac <= 0) return;
    p.shader = SweepGradient(
      colors: [AppColors.blue, color],
      endAngle: 2 * pi * frac,
      transform: const GradientRotation(-pi / 2),
    ).createShader(rect);
    c.drawArc(rect, -pi / 2, 2 * pi * frac, false, p);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.frac != frac || o.color != color;
}

/// 점수 추이 라인 그래프 (왼쪽=오래된 기록).
class ScoreLineChart extends StatelessWidget {
  final List<int> scores;
  const ScoreLineChart({super.key, required this.scores});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, t, _) => CustomPaint(painter: _LinePainter(scores, t), size: Size.infinite),
      );
}

class _LinePainter extends CustomPainter {
  final List<int> scores;
  final double t;
  _LinePainter(this.scores, this.t);

  @override
  void paint(Canvas c, Size s) {
    const left = 26.0, bottom = 18.0, top = 8.0;
    final w = s.width - left - 8, h = s.height - bottom - top;
    final grid = Paint()
      ..color = Colors.white10
      ..strokeWidth = 1;
    for (final v in [0, 50, 100]) {
      final y = top + h * (1 - v / 100);
      c.drawLine(Offset(left, y), Offset(s.width - 8, y), grid);
      final tp = TextPainter(
        text: TextSpan(text: '$v', style: const TextStyle(color: AppColors.muted, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(left - tp.width - 6, y - tp.height / 2));
    }
    if (scores.isEmpty) return;
    Offset pt(int i) => Offset(
          left + (scores.length == 1 ? w / 2 : w * i / (scores.length - 1)),
          top + h * (1 - scores[i].clamp(0, 100) / 100 * t),
        );
    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < scores.length; i++) {
      final a = pt(i - 1), b = pt(i);
      final mx = (a.dx + b.dx) / 2;
      line.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(line)
      ..lineTo(pt(scores.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    c.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.blue.withValues(alpha: 0.45), AppColors.blue.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, top, s.width, h)));
    c.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..shader = const LinearGradient(colors: [AppColors.blue, AppColors.cyan])
              .createShader(Rect.fromLTWH(left, 0, w, s.height)));
    for (var i = 0; i < scores.length; i++) {
      final p = pt(i);
      c.drawCircle(p, 4, Paint()..color = AppColors.navy);
      c.drawCircle(
          p,
          4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AppColors.scoreColor(scores[i]));
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.t != t || o.scores != scores;
}

/// 라벨 + 값 가로 막대 그래프.
class HBarChart extends StatelessWidget {
  final List<(String, double, Color)> bars;
  final double max;
  final String Function(double) format;
  const HBarChart({super.key, required this.bars, required this.max, required this.format});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (label, v, color) in bars)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                  width: 76,
                  child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12), maxLines: 1)),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, c) => Stack(children: [
                    Container(
                        height: 10,
                        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(5))),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: max <= 0 ? 0 : (v / max).clamp(0, 1)),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (_, f, _) => Container(
                        height: 10,
                        width: c.maxWidth * f,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [color.withValues(alpha: 0.6), color]),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(format(v),
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ]),
          ),
      ]);
}
