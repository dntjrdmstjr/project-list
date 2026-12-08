import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../core/car_state.dart';
import '../core/records.dart';
import '../services/coach_service.dart';
import '../game/parking_game.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';

/// Flame 기반 2D 주차 시뮬레이션 + Flutter 터치 조작 패널.
class ParkingScreen extends StatefulWidget {
  const ParkingScreen({super.key});
  @override
  State<ParkingScreen> createState() => _ParkingScreenState();
}

class _ParkingScreenState extends State<ParkingScreen> {
  final car = CarState();
  late final game = ParkingGame(car, Course.perpendicular);
  bool _saved = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    game.hud.addListener(_onHud);
  }

  void _onHud() {
    final h = game.hud.value;
    if (h.phase == Phase.success && !_saved) _save(true);
  }

  void _save(bool success) {
    _saved = true;
    final h = game.hud.value;
    CoachService.saveAndEvaluate(DriveRecord('2D ${game.course.title}', DateTime.now(), h.time.round(), car.distance,
            success ? h.score : 0, '${success ? '성공' : '미완료'} · 충돌 ${h.hits}회 · ${h.time.toStringAsFixed(1)}초',
            success: success, stats: {'collisions': h.hits}))
        .then((r) {
      if (mounted) setState(() => _feedback = r.evaluation);
    });
  }

  void _restart([Course? c]) {
    // 10초 이상 시도 후 실패한 채 재시작하면 '미완료'로 기록
    if (!_saved && game.hud.value.time > 10) _save(false);
    _saved = false;
    _feedback = null;
    game.restart(c);
    setState(() {});
  }

  @override
  void dispose() {
    game.hud.removeListener(_onHud);
    car.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final landscape = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(title: const Text('2D 주차'), toolbarHeight: landscape ? 44 : null, actions: [
        IconButton(tooltip: '다시 시작', onPressed: _restart, icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<Course>(
              showSelectedIcon: false,
              segments: [
                for (final c in Course.values)
                  ButtonSegment(
                    value: c,
                    label: Text(c.title),
                    icon: Icon(c == Course.perpendicular ? Icons.north_rounded : Icons.south_rounded, size: 18),
                  ),
              ],
              selected: {game.course},
              onSelectionChanged: (s) => _restart(s.first),
            ),
          ),
        ),
        Expanded(
          child: DriveLayout(
            car: car,
            view: Stack(children: [
              Positioned.fill(child: GameWidget(game: game)),
              ValueListenableBuilder(
                valueListenable: game.hud,
                builder: (_, h, _) => Stack(children: [
                  Positioned(
                    left: 8,
                    right: 8,
                    top: 8,
                    child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 6, runSpacing: 6, children: [
                      _chip(Icons.timer_outlined, '${h.time.toStringAsFixed(1)}초'),
                      _chip(Icons.car_crash_outlined, '충돌 ${h.hits}', color: h.hits > 0 ? AppColors.red : null),
                      _chip(Icons.u_turn_left,
                          '반경 ${car.turnRadius.isFinite ? car.turnRadius.toStringAsFixed(1) : '∞'}m'),
                    ]),
                  ),
                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(a), child: c),
                      ),
                      child: h.phase == Phase.success
                          ? Center(child: _ResultCard(h, _feedback, onRestart: _restart))
                          : const SizedBox.shrink(),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _chip(IconData icon, String t, {Color? color}) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (color ?? AppColors.navy).withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: (color ?? AppColors.blue).withValues(alpha: 0.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color == null ? AppColors.sky : Colors.white),
          const SizedBox(width: 4),
          Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );
}

class _ResultCard extends StatelessWidget {
  final Hud h;
  final String? feedback;
  final VoidCallback onRestart;
  const _ResultCard(this.h, this.feedback, {required this.onRestart});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.green.withValues(alpha: 0.5)),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('주차 성공!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 12),
                ScoreRing(score: h.score, size: 110, caption: 'AI 평가'),
                const SizedBox(height: 8),
                Text('${h.time.toStringAsFixed(1)}초 · 충돌 ${h.hits}회', style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 12),
                _FeedbackBox(feedback),
                const SizedBox(height: 14),
                FilledButton.icon(onPressed: onRestart, icon: const Icon(Icons.refresh), label: const Text('다시 시작')),
              ]),
            ),
          ),
        ),
      );
}

class _FeedbackBox extends StatelessWidget {
  final String? text;
  const _FeedbackBox(this.text);
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: text == null
            ? const Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 8),
                Text('AI 피드백 생성 중...', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ])
            : SingleChildScrollView(
                child: Text(text!, style: const TextStyle(fontSize: 13, color: AppColors.text, height: 1.45))),
      );
}
