import 'dart:math';
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Alignment, Colors, LinearGradient, RadialGradient, TextPainter, TextSpan, TextStyle;
import '../core/car_state.dart';
import '../theme.dart';

/// 월드 단위: 1m = 10 유닛.
const ppm = 10.0;
const lotW = 22.0, lotH = 32.0, carW = 1.8, carL = 4.6, spotW = 2.8, spotL = 5.5;

enum Course {
  perpendicular('직각 주차', '전면 진입: 차 앞이 벽을 향하도록', 3, 0),
  reverse('후진 주차', '후진 진입: 차 앞이 통로를 향하도록', 2, pi);

  final String title, hint;
  final int spot;
  final double goalHeading;
  const Course(this.title, this.hint, this.spot, this.goalHeading);
}

enum Phase { driving, success }

class Hud {
  final double time;
  final int hits, score;
  final Phase phase;
  const Hud(this.time, this.hits, this.score, this.phase);
}

class ParkingGame extends FlameGame {
  final CarState car;
  Course course;
  final hud = ValueNotifier(const Hud(0, 0, 0, Phase.driving));
  double time = 0;
  int hits = 0, score = 0;
  Phase phase = Phase.driving;
  double _hitCooldown = 0;

  ParkingGame(this.car, this.course)
      : super(camera: CameraComponent.withFixedResolution(width: lotW * ppm, height: lotH * ppm)) {
    restart(); // 빌드 전에 초기화 (빌드 중 notify 방지)
  }

  /// 상단 주차열(0~5) + 하단 주차열(6~11)
  static Rect spot(int i) => i < 6
      ? Rect.fromLTWH(2.6 + i * spotW, 0.6, spotW, spotL)
      : Rect.fromLTWH(2.6 + (i - 6) * spotW, lotH - 0.6 - spotL, spotW, spotL);

  Rect get target => spot(course.spot);

  late List<Rect> obstacles;

  @override
  Color backgroundColor() => AppColors.navy;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(_LotComponent(this));
    world.add(_CarComponent(this));
  }

  void restart([Course? c]) {
    if (c != null) course = c;
    // 목표 칸 양옆에 주차 차량, 빈 칸 하나(목표 외) + 기둥
    obstacles = [
      for (var i = 0; i < 12; i++)
        if (i != course.spot && i != 0 && i != 8) spot(i).deflate(0.45),
      const Rect.fromLTWH(0, 0, 2.4, 0.8), // 기둥/벽
      Rect.fromLTWH(lotW - 2.4, lotH / 2 - 1, 1.2, 2), // 통로 기둥
    ];
    car.reset(x: 3.5, y: lotH / 2, heading: pi / 2);
    time = 0;
    hits = 0;
    score = 0;
    phase = Phase.driving;
    car.say('${course.title} · ${course.hint}');
    _pushHud();
  }

  List<Offset> carCorners([double? x, double? y, double? h]) {
    final cx = x ?? car.x, cy = y ?? car.y, hd = h ?? car.heading;
    final c = cos(hd), s = sin(hd);
    return [
      for (final (dx, dy) in [(-1, -1), (1, -1), (1, 1), (-1, 1)])
        Offset(cx + dx * carW / 2 * c - dy * carL / 2 * s, cy + dx * carW / 2 * s + dy * carL / 2 * c)
    ];
  }

  bool _pointInCar(Offset p) {
    final dx = p.dx - car.x, dy = p.dy - car.y;
    final c = cos(car.heading), s = sin(car.heading);
    final lx = dx * c + dy * s, ly = -dx * s + dy * c;
    return lx.abs() <= carW / 2 && ly.abs() <= carL / 2;
  }

  bool _colliding() {
    final pts = carCorners();
    if (pts.any((p) => p.dx < 0 || p.dy < 0 || p.dx > lotW || p.dy > lotH)) return true;
    for (final o in obstacles) {
      if (pts.any(o.contains)) return true;
      if ([o.topLeft, o.topRight, o.bottomLeft, o.bottomRight].any(_pointInCar)) return true;
    }
    return false;
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Flame은 마운트/레이아웃 중 update(0)을 호출함 → 이때 notify하면 build 중 setState 오류
    if (phase != Phase.driving || dt <= 0) return;
    dt = min(dt, 0.05);
    time += dt;
    _hitCooldown -= dt;
    final px = car.x, py = car.y, ph = car.heading;
    car.tick(dt);
    if (_colliding()) {
      car
        ..x = px
        ..y = py
        ..heading = ph
        ..speed = 0;
      if (_hitCooldown <= 0) {
        hits++;
        _hitCooldown = 1;
        car.say('충돌! 방향을 바꿔 다시 시도하세요. (충돌 $hits회)');
      }
    }
    _checkParked();
    _pushHud();
  }

  /// 목표 방향과의 각도 오차(rad, 0~pi)
  double get headingError {
    final d = (car.heading - course.goalHeading) % (2 * pi);
    return min(d, 2 * pi - d);
  }

  void _checkParked() {
    final inside = carCorners().every(target.contains);
    if (!inside || car.speed != 0 || car.gear != Gear.p) return;
    if (headingError > 0.15) {
      car.say(headingError > pi / 2 ? '진입 방향이 틀렸습니다. ${course.hint}' : '차를 칸과 평행하게 맞추세요.');
      return;
    }
    final offset = (car.x - target.center.dx).abs();
    final overtime = max(0.0, time - 45) / 3;
    score = (100 - hits * 15 - overtime - headingError * 180 / pi * 2 - offset * 20).round().clamp(0, 100);
    phase = Phase.success;
    car.say('주차 성공! ${time.toStringAsFixed(1)}초 · $score점');
  }

  void _pushHud() => hud.value = Hud(time, hits, score, phase);
}

class _LotComponent extends Component {
  final ParkingGame g;
  _LotComponent(this.g);

  double _t = 0;

  static final _asphalt = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF263041), Color(0xFF1C2433)],
    ).createShader(const Rect.fromLTWH(0, 0, lotW * ppm, lotH * ppm));
  static final _line = Paint()
    ..color = Colors.white.withValues(alpha: 0.85)
    ..strokeWidth = 1.3
    ..strokeCap = StrokeCap.square;
  static final _wall = Paint()
    ..color = const Color(0xFF64748B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _shadow = Paint()
    ..color = Colors.black.withValues(alpha: 0.45)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  static final _speckles = () {
    final r = Random(7);
    return [for (var i = 0; i < 380; i++) Offset(r.nextDouble() * lotW * ppm, r.nextDouble() * lotH * ppm)];
  }();
  static const _carColors = [
    Color(0xFFE2E8F0),
    Color(0xFF64748B),
    Color(0xFFB91C1C),
    Color(0xFF0F766E),
    Color(0xFF1E293B),
    Color(0xFFCA8A04),
    Color(0xFF7C3AED),
  ];
  static final List<TextPainter> _labels = [
    for (var i = 0; i < 12; i++)
      TextPainter(
        text: TextSpan(
          text: '${i < 6 ? 'A' : 'B'}${i % 6 + 1}',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 6, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
  ];
  static final _pLabel = TextPainter(
    text: const TextSpan(text: 'P', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
    textDirection: TextDirection.ltr,
  )..layout();

  Rect _s(Rect r) => Rect.fromLTRB(r.left * ppm, r.top * ppm, r.right * ppm, r.bottom * ppm);

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas c) {
    final lot = _s(const Rect.fromLTWH(0, 0, lotW, lotH));
    c.drawRect(lot, _asphalt);
    final speck = Paint()..color = Colors.white.withValues(alpha: 0.035);
    for (final p in _speckles) {
      c.drawCircle(p, 0.7, speck);
    }
    // 통로 중앙 점선 + 진행 화살표
    final mid = lotH / 2 * ppm;
    final dash = Paint()
      ..color = const Color(0xFFFACC15).withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var x = 3.0 * ppm; x < (lotW - 3) * ppm; x += 12) {
      c.drawLine(Offset(x, mid), Offset(x + 6, mid), dash);
    }
    final arrow = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    for (final x in [6.0, 12.0, 18.0]) {
      for (final dy in [-28.0, 28.0]) {
        c.drawPath(
            Path()
              ..moveTo(x * ppm - 4, mid + dy - 6)
              ..lineTo(x * ppm + 4, mid + dy)
              ..lineTo(x * ppm - 4, mid + dy + 6),
            arrow);
      }
    }
    // 목표 칸 (맥동 하이라이트)
    final t = _s(g.target);
    final ok = g.phase == Phase.success;
    final pulse = 0.5 + 0.5 * sin(_t * 4);
    final tc = ok ? const Color(0xFF22C55E) : const Color(0xFF3B82F6);
    c.drawRect(t, Paint()..color = tc.withValues(alpha: 0.14 + 0.12 * pulse));
    c.drawRect(
        t.deflate(1.5),
        Paint()
          ..color = tc.withValues(alpha: 0.5 + 0.4 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    _pLabel.paint(c, t.center - Offset(_pLabel.width / 2, _pLabel.height / 2));
    // 주차 칸 라인 (통로 쪽은 열려 있음)
    for (var i = 0; i < 12; i++) {
      final r = _s(ParkingGame.spot(i));
      final top = i < 6;
      c.drawLine(r.topLeft, r.bottomLeft, _line);
      c.drawLine(r.topRight, r.bottomRight, _line);
      c.drawLine(top ? r.topLeft : r.bottomLeft, top ? r.topRight : r.bottomRight, _line);
      // 카 스토퍼
      final sy = top ? r.top + 4 : r.bottom - 6;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 7, sy, r.width - 14, 2), const Radius.circular(1)),
          Paint()..color = const Color(0xFFFACC15).withValues(alpha: 0.6));
      final lp = _labels[i];
      lp.paint(c, Offset(r.center.dx - lp.width / 2, top ? r.bottom - lp.height - 3 : r.top + 3));
    }
    // 목표 칸 정지선(차 앞 방향 표시)
    final tr = g.target;
    final front = g.course.goalHeading == 0 ? tr.top : tr.bottom;
    final fy = front * ppm + (front == tr.top ? 4 : -4);
    c.drawLine(Offset(tr.left * ppm + 4, fy), Offset(tr.right * ppm - 4, fy),
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
    // 장애물: 주차된 차 / 기둥
    for (final o in g.obstacles) {
      final r = _s(o);
      final isCar = o.width < spotW && o.height > 3;
      if (isCar) {
        _parkedCar(c, r, _carColors[(o.left * 7 + o.top).round() % _carColors.length]);
      } else {
        _pillar(c, r);
      }
    }
    c.drawRect(lot.deflate(1.5), _wall);
  }

  void _parkedCar(Canvas c, Rect r, Color color) {
    final body = RRect.fromRectAndRadius(r, const Radius.circular(5));
    c.drawRRect(body.shift(const Offset(1.5, 2)), _shadow);
    c.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(colors: [Color.lerp(color, Colors.black, 0.25)!, color, Color.lerp(color, Colors.black, 0.25)!])
              .createShader(r));
    final glass = Paint()..color = const Color(0xFF0B1222).withValues(alpha: 0.85);
    final w = r.width, l = r.height;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 2, r.top + l * 0.22, w - 4, l * 0.17), const Radius.circular(3)), glass);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 2, r.top + l * 0.72, w - 4, l * 0.11), const Radius.circular(3)), glass);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 3, r.top + l * 0.41, w - 6, l * 0.29), const Radius.circular(2)),
        Paint()..color = Colors.black.withValues(alpha: 0.12));
  }

  void _pillar(Canvas c, Rect r) {
    c.drawRect(r.shift(const Offset(1, 1.5)), _shadow);
    c.drawRect(r, Paint()..color = const Color(0xFF94A3B8));
    c.save();
    c.clipRect(r);
    final stripe = Paint()
      ..color = const Color(0xFFFACC15)
      ..strokeWidth = 3;
    for (var x = r.left - r.height; x < r.right; x += 8) {
      c.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), stripe);
    }
    c.restore();
    c.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black38);
  }
}

class _CarComponent extends PositionComponent {
  final ParkingGame g;
  _CarComponent(this.g) : super(size: Vector2(carW * ppm, carL * ppm), anchor: Anchor.center, priority: 1);

  double _blink = 0;

  @override
  void update(double dt) {
    position.setValues(g.car.x * ppm, g.car.y * ppm);
    angle = g.car.heading;
    _blink = (_blink + dt) % 0.9;
  }

  @override
  void render(Canvas c) {
    final car = g.car;
    final w = size.x, l = size.y;
    // 전조등 빛 (시동 ON)
    if (car.engineOn) {
      final beam = Paint()
        ..shader = RadialGradient(
          center: Alignment.bottomCenter,
          radius: 1,
          colors: [const Color(0xFFFFF7AE).withValues(alpha: 0.28), const Color(0x00FFF7AE)],
        ).createShader(Rect.fromLTWH(-w * 0.4, -l * 0.7, w * 1.8, l * 0.7));
      c.drawPath(
          Path()
            ..moveTo(2, 1)
            ..lineTo(w - 2, 1)
            ..lineTo(w + w * 0.4, -l * 0.7)
            ..lineTo(-w * 0.4, -l * 0.7)
            ..close(),
          beam);
    }
    // 후진 가이드라인(예상 궤적)
    if (car.gear == Gear.r) {
      for (final side in [-1.0, 1.0]) {
        var hx = 0.0, hy = 0.0, hd = 0.0;
        final pts = <Offset>[];
        for (var i = 0; i < 25; i++) {
          hd -= 0.2 * tan(car.steerAngle) / CarState.wheelBase;
          hx -= sin(hd) * 0.2 * ppm;
          hy += cos(hd) * 0.2 * ppm;
          pts.add(Offset(w / 2 + hx + side * cos(hd) * w / 2, l + hy + side * sin(hd) * w / 2));
        }
        for (var i = 1; i < pts.length; i++) {
          final col = i < 6
              ? const Color(0xFFEF4444)
              : i < 14
                  ? const Color(0xFFFACC15)
                  : const Color(0xFF22C55E);
          c.drawLine(pts[i - 1], pts[i],
              Paint()
                ..color = col.withValues(alpha: 0.85)
                ..strokeWidth = 1.2
                ..strokeCap = StrokeCap.round);
        }
        for (final i in [5, 13, 24]) {
          final p = pts[i], q = Offset(w / 2 + (pts[i].dx - w / 2) * 0.6, pts[i].dy);
          c.drawLine(p, q, Paint()
            ..color = Colors.white54
            ..strokeWidth = 0.8);
        }
      }
    }
    // 그림자
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, l), const Radius.circular(6));
    c.drawRRect(body.shift(const Offset(2, 3)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    // 바퀴
    final tire = Paint()..color = const Color(0xFF0A0A0A);
    for (final (x, y, front) in [(0.0, l * 0.2, true), (w, l * 0.2, true), (0.0, l * 0.8, false), (w, l * 0.8, false)]) {
      c.save();
      c.translate(x, y);
      if (front) c.rotate(car.steerAngle);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 3.2, height: 7.5), const Radius.circular(1.2)), tire);
      c.restore();
    }
    // 차체
    final success = g.phase == Phase.success;
    final base = success ? const Color(0xFF22C55E) : AppColors.blue;
    c.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            colors: [Color.lerp(base, Colors.black, 0.3)!, Color.lerp(base, Colors.white, 0.15)!, Color.lerp(base, Colors.black, 0.3)!],
          ).createShader(Rect.fromLTWH(0, 0, w, l)));
    // 사이드 미러
    final mirror = Paint()..color = Color.lerp(base, Colors.black, 0.35)!;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-2, l * 0.3, 2.5, 2), const Radius.circular(1)), mirror);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w - 0.5, l * 0.3, 2.5, 2), const Radius.circular(1)), mirror);
    // 유리창 + 지붕
    final glass = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF93C5FD), Color(0xFF0F172A)],
      ).createShader(Rect.fromLTWH(0, l * 0.2, w, l * 0.2));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(2, l * 0.22, w - 4, l * 0.17), const Radius.circular(3)), glass);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(2, l * 0.73, w - 4, l * 0.11), const Radius.circular(3)),
        Paint()..color = AppColors.navy);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(3, l * 0.41, w - 6, l * 0.3), const Radius.circular(3)),
        Paint()..color = Color.lerp(base, Colors.black, 0.18)!);
    c.drawRRect(
        body,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7);
    // 전조등 / 후미등
    final head = Paint()..color = car.engineOn ? const Color(0xFFFFF59D) : const Color(0xFFCBD5E1);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(2, 0.6, 4.5, 2), const Radius.circular(1)), head);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w - 6.5, 0.6, 4.5, 2), const Radius.circular(1)), head);
    final tailColor = car.brake
        ? const Color(0xFFFF3B3B)
        : car.gear == Gear.r
            ? Colors.white
            : const Color(0xFF8B1E1E);
    if (car.brake || car.gear == Gear.r) {
      final glow = Paint()
        ..color = tailColor.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      c.drawCircle(Offset(4, l - 1.5), 3.5, glow);
      c.drawCircle(Offset(w - 4, l - 1.5), 3.5, glow);
    }
    final tail = Paint()..color = tailColor;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(2, l - 2.6, 4.5, 2), const Radius.circular(1)), tail);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w - 6.5, l - 2.6, 4.5, 2), const Radius.circular(1)), tail);
    // 방향지시등
    if (_blink < 0.45) {
      final amber = Paint()
        ..color = Colors.amber
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
      final s = car.signal;
      if (s == Signal.left || s == Signal.hazard) {
        c.drawCircle(const Offset(1.5, 3), 2.2, amber);
        c.drawCircle(Offset(1.5, l - 3), 2.2, amber);
      }
      if (s == Signal.right || s == Signal.hazard) {
        c.drawCircle(Offset(w - 1.5, 3), 2.2, amber);
        c.drawCircle(Offset(w - 1.5, l - 3), 2.2, amber);
      }
    }
  }
}
