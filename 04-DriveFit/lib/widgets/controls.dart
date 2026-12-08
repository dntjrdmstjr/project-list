import 'dart:async';
import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/car_state.dart';
import '../theme.dart';

/// 화면 방향에 맞춰 시뮬레이션 뷰와 조작계를 배치한다.
/// 세로: 뷰 위 + 계기판 아래. 가로: 왼쪽 핸들 · 가운데 뷰 · 오른쪽 페달.
/// [overlay]가 true면 가로 화면에서 뷰를 전체 화면으로 깔고 조작계를 그 위에 띄운다.
class DriveLayout extends StatelessWidget {
  final CarState car;
  final Widget view;
  final bool overlay;
  const DriveLayout({super.key, required this.car, required this.view, this.overlay = false});

  static Widget _fit(Widget c, Alignment a) => Align(alignment: a, child: FittedBox(child: c));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width <= size.height) {
      return Column(children: [Expanded(child: view), ControlPanel(car: car)]);
    }
    final left = SteerCluster(car: car);
    final right = PedalCluster(car: car);
    if (overlay) {
      return LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        return Stack(children: [
          Positioned.fill(child: view),
          Positioned(
            left: 12, bottom: 10, width: w * 0.25, height: h * 0.66,
            child: _fit(left, Alignment.bottomLeft),
          ),
          Positioned(
            right: 12, bottom: 10, width: w * 0.29, height: h * 0.62,
            child: _fit(right, Alignment.bottomRight),
          ),
          Positioned(left: w * 0.29, right: w * 0.32, bottom: 12, child: MessageBar(car: car, translucent: true)),
        ]);
      });
    }
    return ColoredBox(
      color: AppColors.navy,
      child: SafeArea(
        top: false,
        child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 6), child: MessageBar(car: car)),
          Expanded(
            child: Row(children: [
              SizedBox(
                width: size.width * 0.25,
                child: Padding(padding: const EdgeInsets.all(8), child: _fit(left, Alignment.center)),
              ),
              Expanded(
                child: ClipRRect(borderRadius: BorderRadius.circular(18), child: view),
              ),
              SizedBox(
                width: size.width * 0.28,
                child: Padding(padding: const EdgeInsets.all(8), child: _fit(right, Alignment.center)),
              ),
            ]),
          ),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}

/// 세로 화면용 계기판(엔진·기어·지시등·핸들·페달·속도계).
class ControlPanel extends StatelessWidget {
  final CarState car;
  const ControlPanel({super.key, required this.car});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.card, AppColors.navy],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.blue.withValues(alpha: 0.35))),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, -4))],
      ),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: FittedBox(
              child: SizedBox(
                width: 392,
                height: 360,
                child: Column(children: [
                  MessageBar(car: car),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 186,
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      SizedBox(width: 186, height: 186, child: SteeringWheel(car: car)),
                      SizedBox(
                        width: 120,
                        child: Column(children: [
                          SizedBox(width: 120, height: 120, child: _LiveSpeedometer(car: car)),
                          const SizedBox(height: 10),
                          SizedBox(width: 120, height: 50, child: SignalButtons(car: car)),
                        ]),
                      ),
                      SizedBox(width: 68, height: 186, child: GearShifter(car: car)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 104,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      SizedBox(width: 88, height: 88, child: EngineButton(car: car)),
                      const Spacer(),
                      SizedBox(width: 150, height: 86, child: _brake(car)),
                      const SizedBox(width: 14),
                      SizedBox(width: 92, height: 104, child: _accel(car)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _brake(CarState car) => ListenableBuilder(
      listenable: car,
      builder: (_, _) => Pedal(label: '브레이크', color: AppColors.red, active: car.brake, onChanged: car.setBrake),
    );

Widget _accel(CarState car) => ListenableBuilder(
      listenable: car,
      builder: (_, _) =>
          Pedal(label: '가속', color: AppColors.blue, active: car.throttle, onChanged: car.setThrottle, narrow: true),
    );

/// 가로 화면 왼쪽: 지시등 + 핸들.
class SteerCluster extends StatelessWidget {
  final CarState car;
  const SteerCluster({super.key, required this.car});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        height: 284,
        child: Column(children: [
          SizedBox(width: 180, height: 50, child: SignalButtons(car: car)),
          const SizedBox(height: 14),
          SizedBox(width: 220, height: 220, child: SteeringWheel(car: car)),
        ]),
      );
}

/// 가로 화면 오른쪽: 속도계 + 시동 + 기어 + 페달.
class PedalCluster extends StatelessWidget {
  final CarState car;
  const PedalCluster({super.key, required this.car});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 244,
        height: 292,
        child: Column(children: [
          SizedBox(
            height: 124,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              SizedBox(width: 124, height: 124, child: _LiveSpeedometer(car: car)),
              SizedBox(width: 86, height: 86, child: EngineButton(car: car)),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 156,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              SizedBox(width: 60, height: 156, child: GearShifter(car: car)),
              const Spacer(),
              SizedBox(width: 92, height: 112, child: _brake(car)),
              const SizedBox(width: 10),
              SizedBox(width: 64, height: 146, child: _accel(car)),
            ]),
          ),
        ]),
      );
}

/// 안내 메시지 바 (메시지가 바뀌면 부드럽게 전환).
class MessageBar extends StatelessWidget {
  final CarState car;
  final bool translucent;
  const MessageBar({super.key, required this.car, this.translucent = false});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: car,
        builder: (_, _) => Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.navy.withValues(alpha: translucent ? 0.72 : 0.9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            const Icon(Icons.assistant_navigation, size: 16, color: AppColors.sky),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                child: Text(
                  car.message,
                  key: ValueKey(car.message),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12.5, height: 1.3),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// START/STOP 원형 시동 버튼.
class EngineButton extends StatelessWidget {
  final CarState car;
  const EngineButton({super.key, required this.car});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: car,
        builder: (_, _) {
          final on = car.engineOn;
          final glow = on ? AppColors.green : AppColors.blue;
          return Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF64748B), Color(0xFF1E293B)],
              ),
              boxShadow: [
                BoxShadow(color: glow.withValues(alpha: on ? 0.55 : 0.15), blurRadius: on ? 18 : 8),
              ],
            ),
            padding: const EdgeInsets.all(4),
            child: Material(
              color: const Color(0xFF0B1222),
              shape: CircleBorder(side: BorderSide(color: glow.withValues(alpha: on ? 1 : 0.5), width: 2)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  car.toggleEngine();
                },
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.power_settings_new, size: 20, color: on ? AppColors.green : AppColors.muted),
                    Text(on ? 'ON' : '시동',
                        style: TextStyle(
                            color: on ? AppColors.green : AppColors.text, fontWeight: FontWeight.w800, fontSize: 15)),
                    const Text('START·STOP', style: TextStyle(color: AppColors.muted, fontSize: 7.5, letterSpacing: 0.8)),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

/// 세로 게이트형 기어 레버. 탭하거나 위아래로 끌어서 변경.
class GearShifter extends StatefulWidget {
  final CarState car;
  const GearShifter({super.key, required this.car});
  @override
  State<GearShifter> createState() => _GearShifterState();
}

class _GearShifterState extends State<GearShifter> {
  Gear? _dragTarget;

  void _select(Gear g) {
    final car = widget.car;
    final before = car.gear;
    car.setGear(g);
    if (car.gear != before) HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.car,
        builder: (_, _) {
          final idx = Gear.values.indexOf(widget.car.gear);
          return LayoutBuilder(builder: (context, c) {
            final slot = c.maxHeight / Gear.values.length;
            return GestureDetector(
              onVerticalDragStart: (_) => _dragTarget = null,
              onVerticalDragUpdate: (d) {
                final i = (d.localPosition.dy / slot).floor().clamp(0, Gear.values.length - 1);
                final g = Gear.values[i];
                if (g != _dragTarget && g != widget.car.gear) {
                  _dragTarget = g;
                  _select(g);
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1222),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Stack(children: [
                  // 게이트 홈
                  Center(
                    child: Container(
                      width: 4,
                      margin: EdgeInsets.symmetric(vertical: slot / 2),
                      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    alignment: Alignment(0, -1 + 2 * idx / (Gear.values.length - 1)),
                    child: Container(
                      height: slot - 8,
                      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: AppColors.blueGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: AppColors.blue.withValues(alpha: 0.6), blurRadius: 12)],
                      ),
                    ),
                  ),
                  Column(children: [
                    for (final g in Gear.values)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _select(g),
                          child: Center(
                            child: Text(g.label,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: g == widget.car.gear
                                      ? Colors.white
                                      : g == Gear.r
                                          ? AppColors.red.withValues(alpha: 0.8)
                                          : AppColors.muted,
                                )),
                          ),
                        ),
                      ),
                  ]),
                ]),
              ),
            );
          });
        },
      );
}

/// 좌·비상·우 방향지시등 버튼 (점멸).
class SignalButtons extends StatefulWidget {
  final CarState car;
  const SignalButtons({super.key, required this.car});
  @override
  State<SignalButtons> createState() => _SignalButtonsState();
}

class _SignalButtonsState extends State<SignalButtons> {
  bool blink = false;
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    widget.car.addListener(_onCar);
    _t = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (widget.car.signal != Signal.none || blink) setState(() => blink = !blink);
    });
  }

  Signal _last = Signal.none;
  void _onCar() {
    if (widget.car.signal != _last) setState(() => _last = widget.car.signal);
  }

  @override
  void dispose() {
    _t.cancel();
    widget.car.removeListener(_onCar);
    super.dispose();
  }

  Widget _btn(IconData icon, Signal s, bool lit, Color litColor) {
    final on = lit && blink;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: const Color(0xFF0B1222),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: lit ? litColor.withValues(alpha: 0.8) : AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              HapticFeedback.selectionClick();
              widget.car.setSignal(s);
            },
            child: Center(
              child: Icon(icon,
                  size: 26,
                  color: on ? litColor : AppColors.muted.withValues(alpha: 0.6),
                  shadows: on ? [Shadow(color: litColor, blurRadius: 12)] : null),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.car.signal;
    return Row(children: [
      _btn(Icons.arrow_back_rounded, Signal.left, s == Signal.left || s == Signal.hazard, AppColors.green),
      _btn(Icons.warning_rounded, Signal.hazard, s == Signal.hazard, AppColors.red),
      _btn(Icons.arrow_forward_rounded, Signal.right, s == Signal.right || s == Signal.hazard, AppColors.green),
    ]);
  }
}

/// 실제 핸들처럼 원을 따라 돌리는 스티어링 휠. 두 번 탭하면 중앙 복귀.
class SteeringWheel extends StatefulWidget {
  final CarState car;
  const SteeringWheel({super.key, required this.car});

  /// 핸들 그래픽 최대 회전각(한쪽, rad) — steering ±1 에 대응.
  static const visualLock = pi * 1.5;

  @override
  State<SteeringWheel> createState() => _SteeringWheelState();
}

class _SteeringWheelState extends State<SteeringWheel> {
  double? _last;

  double? _angle(Offset p, Size s) {
    final v = p - s.center(Offset.zero);
    if (v.distance < s.shortestSide * 0.08) return null; // 중심부는 각도가 불안정
    return atan2(v.dy, v.dx);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final size = c.biggest;
        return GestureDetector(
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (d) => _last = _angle(d.localPosition, size),
          onPanUpdate: (d) {
            final a = _angle(d.localPosition, size);
            if (a == null) return;
            if (_last != null) {
              var delta = a - _last!;
              if (delta > pi) delta -= 2 * pi;
              if (delta < -pi) delta += 2 * pi;
              widget.car.setSteering(widget.car.steering + delta / SteeringWheel.visualLock);
            }
            _last = a;
          },
          onPanEnd: (_) => _last = null,
          onDoubleTap: () {
            HapticFeedback.lightImpact();
            widget.car.setSteering(0);
          },
          child: ListenableBuilder(
            listenable: widget.car,
            builder: (_, _) => Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _WheelPainter(widget.car.steering))),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.navy.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(8)),
                  child: Text('${(widget.car.steering * 540).round()}°',
                      style: const TextStyle(color: AppColors.sky, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        );
      });
}

class _WheelPainter extends CustomPainter {
  final double steering;
  _WheelPainter(this.steering);

  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final r = s.shortestSide / 2;
    final rimW = r * 0.17;
    final rimR = r - rimW / 2 - 2;
    // 그림자
    c.drawCircle(center + const Offset(0, 4), rimR + rimW / 2,
        Paint()
          ..color = Colors.black54
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(steering * SteeringWheel.visualLock);
    // 스포크 3개 (좌·우·아래)
    final spoke = Paint()
      ..shader = const LinearGradient(colors: [Color(0xFF475569), Color(0xFF1E293B)])
          .createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    for (final a in [0.0, pi, pi / 2]) {
      c.save();
      c.rotate(a);
      final w = a == pi / 2 ? r * 0.26 : r * 0.2;
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(r * 0.2, -w / 2, rimR - r * 0.2, w), Radius.circular(w / 2)), spoke);
      c.restore();
    }
    // 림
    final rimRect = Rect.fromCircle(center: Offset.zero, radius: rimR);
    c.drawCircle(
        Offset.zero,
        rimR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rimW
          ..shader = const SweepGradient(colors: [
            Color(0xFF111827),
            Color(0xFF334155),
            Color(0xFF111827),
            Color(0xFF334155),
            Color(0xFF111827),
          ]).createShader(rimRect));
    // 그립 질감
    final grip = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.2;
    for (var i = 0; i < 48; i++) {
      final a = i * pi / 24;
      final d = Offset(cos(a), sin(a));
      c.drawLine(d * (rimR - rimW * 0.4), d * (rimR + rimW * 0.4), grip);
    }
    // 하이라이트
    c.drawArc(
        rimRect,
        -pi * 0.9,
        pi * 0.5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rimW * 0.25
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.12));
    // 12시 방향 센터 마커
    c.drawArc(
        rimRect,
        -pi / 2 - 0.1,
        0.2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rimW
          ..color = AppColors.sky);
    // 허브(에어백)
    c.drawCircle(
        Offset.zero,
        r * 0.32,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFF334155), Color(0xFF0F172A)])
              .createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.32)));
    c.drawCircle(
        Offset.zero,
        r * 0.32,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.blue.withValues(alpha: 0.7));
    final tp = TextPainter(
      text: TextSpan(
          text: 'DF',
          style: TextStyle(
              color: AppColors.sky, fontSize: r * 0.16, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter o) => o.steering != steering;
}

/// 누르는 동안만 활성화되는 페달. 여러 손가락이 닿아도 모두 떼야 해제(멀티터치 안전).
class Pedal extends StatefulWidget {
  final String label;
  final Color color;
  final bool active;
  final bool narrow;
  final ValueChanged<bool> onChanged;
  const Pedal(
      {super.key,
      required this.label,
      required this.color,
      required this.active,
      required this.onChanged,
      this.narrow = false});

  @override
  State<Pedal> createState() => _PedalState();
}

class _PedalState extends State<Pedal> {
  final _pointers = <int>{};

  void _down(PointerEvent e) {
    if (_pointers.isEmpty) {
      HapticFeedback.lightImpact();
      widget.onChanged(true);
    }
    _pointers.add(e.pointer);
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.isEmpty) widget.onChanged(false);
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.active ? 1 : 0),
          duration: const Duration(milliseconds: 90),
          builder: (_, t, child) => Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.003)
              ..rotateX(-0.45 * t),
            child: CustomPaint(
              painter: _PedalPainter(widget.color, t, widget.narrow),
              child: child,
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(widget.label,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
            ),
          ),
        ),
      );
}

class _PedalPainter extends CustomPainter {
  final Color color;
  final double t;
  final bool narrow;
  _PedalPainter(this.color, this.t, this.narrow);

  @override
  void paint(Canvas c, Size s) {
    final inset = s.width * (narrow ? 0.08 : 0.06);
    // 아래가 약간 좁은 사다리꼴 페달
    final path = Path()
      ..moveTo(0, 10)
      ..quadraticBezierTo(0, 0, 10, 0)
      ..lineTo(s.width - 10, 0)
      ..quadraticBezierTo(s.width, 0, s.width, 10)
      ..lineTo(s.width - inset, s.height - 10)
      ..quadraticBezierTo(s.width - inset, s.height, s.width - inset - 10, s.height)
      ..lineTo(inset + 10, s.height)
      ..quadraticBezierTo(inset, s.height, inset, s.height - 10)
      ..close();
    final rect = Offset.zero & s;
    if (t > 0) {
      c.drawPath(
          path,
          Paint()
            ..color = color.withValues(alpha: 0.6 * t)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    }
    c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(const Color(0xFF475569), color, 0.35 + 0.5 * t)!,
              Color.lerp(const Color(0xFF1E293B), color, 0.15 + 0.5 * t)!,
            ],
          ).createShader(rect));
    // 고무 미끄럼 방지 홈
    final ridge = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final gap = narrow ? 12.0 : 11.0;
    for (var y = 14.0; y < s.height - 10; y += gap) {
      c.drawLine(Offset(inset + 10, y), Offset(s.width - inset - 10, y), ridge);
    }
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Color.lerp(AppColors.border, color, t)!);
  }

  @override
  bool shouldRepaint(_PedalPainter o) => o.t != t || o.color != color;
}

class _LiveSpeedometer extends StatelessWidget {
  final CarState car;
  const _LiveSpeedometer({required this.car});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: car,
        builder: (_, _) => Speedometer(speed: car.speed.abs(), gear: car.gear, engineOn: car.engineOn),
      );
}

/// 디지털 계기판 스타일 속도계.
class Speedometer extends StatelessWidget {
  final double speed;
  final Gear? gear;
  final bool engineOn;
  const Speedometer({super.key, required this.speed, this.gear, this.engineOn = true});
  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _SpeedPainter(speed, gear, engineOn)));
}

class _SpeedPainter extends CustomPainter {
  final double speed;
  final Gear? gear;
  final bool engineOn;
  _SpeedPainter(this.speed, this.gear, this.engineOn);

  void _text(Canvas c, String t, Offset at, TextStyle st) {
    final tp = TextPainter(text: TextSpan(text: t, style: st), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final r = s.shortestSide / 2;
    final bezel = Rect.fromCircle(center: center, radius: r);
    c.drawCircle(center, r,
        Paint()..shader = const RadialGradient(colors: [Color(0xFF1E293B), Color(0xFF070B14)]).createShader(bezel));
    c.drawCircle(
        center,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.blue.withValues(alpha: engineOn ? 0.55 : 0.2));

    const start = pi * 0.75, sweep = pi * 1.5;
    final arcR = r * 0.78;
    final arcRect = Rect.fromCircle(center: center, radius: arcR);
    final stroke = r * 0.085;
    c.drawArc(
        arcRect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = Colors.white10);
    final frac = (speed / CarState.maxForward).clamp(0.0, 1.0);
    if (frac > 0.002) {
      c.drawArc(
          arcRect,
          start,
          sweep * frac,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..shader = const SweepGradient(
              startAngle: 0,
              endAngle: sweep,
              colors: [AppColors.blue, AppColors.cyan, AppColors.amber, AppColors.red],
              stops: [0, 0.55, 0.8, 1],
              transform: GradientRotation(start),
            ).createShader(arcRect));
      final tipA = start + sweep * frac;
      final tip = center + Offset(cos(tipA), sin(tipA)) * arcR;
      c.drawCircle(
          tip,
          stroke * 0.9,
          Paint()
            ..color = AppColors.cyan
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      c.drawCircle(tip, stroke * 0.45, Paint()..color = Colors.white);
    }
    // 눈금
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var v = 0; v <= CarState.maxForward; v += 5) {
      final a = start + sweep * v / CarState.maxForward;
      final d = Offset(cos(a), sin(a));
      final major = v % 20 == 0;
      tick
        ..color = major ? Colors.white70 : Colors.white24
        ..strokeWidth = major ? 2 : 1;
      c.drawLine(center + d * (r * 0.93), center + d * (r * (major ? 0.84 : 0.88)), tick);
      if (major) {
        _text(c, '$v', center + d * (r * 0.62),
            TextStyle(color: AppColors.muted, fontSize: r * 0.11, fontWeight: FontWeight.w600));
      }
    }
    // 디지털 숫자
    _text(
        c,
        '${speed.round()}',
        center + Offset(0, -r * 0.04),
        TextStyle(
          color: engineOn ? Colors.white : AppColors.muted,
          fontSize: r * 0.42,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
          shadows: engineOn ? [Shadow(color: AppColors.blue.withValues(alpha: 0.8), blurRadius: 12)] : null,
        ));
    _text(c, 'km/h', center + Offset(0, r * 0.26),
        TextStyle(color: AppColors.muted, fontSize: r * 0.12, fontWeight: FontWeight.w600));
    if (gear != null) {
      final gc = switch (gear!) {
        Gear.d => AppColors.green,
        Gear.r => AppColors.red,
        Gear.n => AppColors.amber,
        Gear.p => AppColors.sky,
      };
      final box = Rect.fromCenter(center: center + Offset(0, r * 0.56), width: r * 0.34, height: r * 0.26);
      c.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(r * 0.06)), Paint()..color = gc.withValues(alpha: 0.18));
      _text(c, gear!.label, box.center, TextStyle(color: gc, fontSize: r * 0.18, fontWeight: FontWeight.w900));
    }
  }

  @override
  bool shouldRepaint(_SpeedPainter o) => o.speed != speed || o.gear != gear || o.engineOn != engineOn;
}

/// 시뮬레이션 루프를 돌리는 믹스인.
mixin SimLoop<T extends StatefulWidget> on State<T> {
  Timer? _loop;
  void startLoop(void Function(double dt) step) {
    _loop = Timer.periodic(const Duration(milliseconds: 33), (_) => step(0.033));
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }
}
