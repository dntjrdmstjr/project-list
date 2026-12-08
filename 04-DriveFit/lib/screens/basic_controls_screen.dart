import 'package:flutter/material.dart';
import '../core/car_state.dart';
import '../core/records.dart';
import '../theme.dart';
import '../widgets/controls.dart';

class BasicControlsScreen extends StatefulWidget {
  const BasicControlsScreen({super.key});
  @override
  State<BasicControlsScreen> createState() => _BasicControlsScreenState();
}

class _BasicControlsScreenState extends State<BasicControlsScreen> with SimLoop {
  final car = CarState();
  final done = <int>{};
  final started = DateTime.now();
  bool saved = false;

  late final List<(String, bool Function())> steps = [
    ('브레이크를 밟고 시동 걸기', () => car.engineOn),
    ('D 기어 넣기', () => car.gear == Gear.d),
    ('왼쪽 방향지시등 켜기', () => car.signal == Signal.left),
    ('가속 페달로 20km/h 이상', () => car.speed >= 20),
    ('핸들을 좌우로 돌려보기', () => car.steering.abs() > 0.5),
    ('브레이크로 완전히 정지', () => done.contains(3) && car.speed == 0),
    ('P 기어 후 시동 끄기', () => done.contains(5) && car.gear == Gear.p && !car.engineOn),
  ];

  static const _icons = [
    Icons.power_settings_new,
    Icons.settings_input_composite,
    Icons.turn_left,
    Icons.speed,
    Icons.sports_motorsports_outlined,
    Icons.front_hand_outlined,
    Icons.local_parking,
  ];

  @override
  void initState() {
    super.initState();
    startLoop((dt) {
      car.tick(dt);
      for (var i = 0; i < steps.length; i++) {
        if (!done.contains(i) && (i == 0 || done.contains(i - 1)) && steps[i].$2()) done.add(i);
      }
      if (done.length == steps.length && !saved) _finish();
    });
  }

  Future<void> _finish() async {
    saved = true;
    car.say('기본 조작 연습 완료! 🎉');
    await RecordStore.add(DriveRecord('기본 조작', DateTime.now(),
        DateTime.now().difference(started).inSeconds, car.distance, 100, '모든 단계 완료'));
  }

  @override
  Widget build(BuildContext context) {
    final landscape = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(title: const Text('기본 조작'), toolbarHeight: landscape ? 44 : null),
      body: DriveLayout(
        car: car,
        view: ColoredBox(
          color: AppColors.navy,
          child: ListenableBuilder(
            listenable: car,
            builder: (_, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
              _progress(),
              const SizedBox(height: 12),
              for (var i = 0; i < steps.length; i++) _step(i),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _progress() {
    final f = done.length / steps.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), AppColors.card]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        SizedBox(
          width: 48,
          height: 48,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: f),
            duration: const Duration(milliseconds: 400),
            builder: (_, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: 5,
              backgroundColor: Colors.white10,
              color: f == 1 ? AppColors.green : AppColors.sky,
              strokeCap: StrokeCap.round,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f == 1 ? '모든 단계 완료!' : '단계 ${done.length + 1} / ${steps.length}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
            const Text('순서대로 하나씩 따라 해 보세요', style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
      ]),
    );
  }

  Widget _step(int i) {
    final ok = done.contains(i);
    final current = done.length == i;
    final color = ok ? AppColors.green : current ? AppColors.blue : AppColors.border;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: current ? AppColors.blue.withValues(alpha: 0.14) : AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: current || ok ? 0.8 : 0.4)),
      ),
      child: Row(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 32,
          height: 32,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: ok || current ? 0.9 : 0.3)),
          child: Icon(ok ? Icons.check_rounded : _icons[i], size: 18, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text('${i + 1}. ${steps[i].$1}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                color: ok ? AppColors.muted : current ? Colors.white : AppColors.text,
                decoration: ok ? TextDecoration.lineThrough : null,
                decorationColor: AppColors.muted,
              )),
        ),
      ]),
    );
  }
}
