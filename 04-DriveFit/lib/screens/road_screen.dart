import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/car_state.dart';
import '../core/records.dart';
import '../services/coach_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/controls.dart';
import '../widgets/weather_widget.dart';

/// Three.js(WebView) 1인칭 도로주행. 조작 입력은 Flutter → JS, 상태·이벤트·결과는 JS → Flutter.
/// 가로 화면 전용(진입 시 가로 고정 + 몰입 모드, 나갈 때 복원).
class RoadScreen extends StatefulWidget {
  const RoadScreen({super.key});
  @override
  State<RoadScreen> createState() => _RoadScreenState();
}

class _RoadScreenState extends State<RoadScreen> {
  final car = CarState();
  late final WebViewController web;
  String _lastInput = '';
  bool _ready = false;
  Map<String, dynamic> _state = {};
  Map<String, dynamic>? _result;
  String? _feedback;
  String? _error;
  String _city = '서울';
  Weather _weather = const Weather(WeatherKind.clear, '', '수동 선택');
  bool _loadingWeather = false;
  bool _showWeather = false;

  Future<void> _loadWeather(String city) async {
    setState(() {
      _city = city;
      _loadingWeather = true;
    });
    final w = await WeatherService.fetch(city);
    if (!mounted) return;
    setState(() => _loadingWeather = false);
    if (w == null) {
      car.say('날씨 API 연결 실패 – 수동으로 날씨를 선택하세요. (주행은 정상 진행)');
    } else {
      _applyWeather(w);
    }
  }

  void _applyWeather(Weather w) {
    setState(() => _weather = w);
    if (_ready) web.runJavaScript("setWeather('${w.kind.name}')");
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.navy)
      ..addJavaScriptChannel('DriveFit', onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onWebResourceError: (e) => setState(() => _error = '3D 화면 로드 오류: ${e.description}'),
      ))
      ..loadFlutterAsset('assets/web/road.html');
    car.addListener(_pushInput);
    car.say('시동 → D 기어 → 가속. 신호와 차선을 지켜 파란 결승선까지 주행 후 정지하세요.');
  }

  void _pushInput() {
    if (!_ready) return;
    final s = jsonEncode(car.toInput());
    if (s == _lastInput) return;
    _lastInput = s;
    web.runJavaScript('setInput($s)');
  }

  void _onMessage(String raw) {
    final Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['type']) {
      case 'error':
        setState(() => _error = '3D 엔진 오류: ${m['msg']}');
      case 'ready':
        _ready = true;
        _lastInput = '';
        _pushInput();
        web.runJavaScript("setWeather('${_weather.kind.name}')");
      case 'state':
        car.syncSpeed((m['speed'] as num).toDouble());
        setState(() => _state = m);
      case 'event':
        car.say(m['msg'] as String);
        HapticFeedback.heavyImpact();
      case 'result':
        setState(() => _result = m);
        car.say('주행 완료! ${m['score']}점');
        final stats = {
          for (final k in ['collisions', 'redLights', 'laneDepartures', 'unsignaledChanges']) k: m[k] as int
        };
        CoachService.saveAndEvaluate(DriveRecord(
          '3D 도로주행',
          DateTime.now(),
          m['seconds'] as int,
          (m['meters'] as num).toDouble(),
          m['score'] as int,
          '충돌 ${m['collisions']} · 신호위반 ${m['redLights']} · 차선이탈 ${m['laneDepartures']} · 지시등미사용 ${m['unsignaledChanges']}',
          success: true,
          stats: stats,
          weather: _weather.kind.label,
        )).then((r) {
          if (mounted) setState(() => _feedback = r.evaluation);
        });
    }
  }

  void _restart() {
    car.reset();
    web.runJavaScript('reset()');
    setState(() {
      _result = null;
      _feedback = null;
    });
    car.say('다시 시작합니다. 브레이크를 밟고 시동을 거세요.');
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    car.removeListener(_pushInput);
    car.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.navy,
        body: DriveLayout(
          car: car,
          overlay: true,
          view: Stack(children: [
            Positioned.fill(child: WebViewWidget(controller: web)),
            Positioned(left: 0, right: 0, top: 0, child: SafeArea(bottom: false, child: _topHud())),
            if (_result != null) Center(child: _resultCard(_result!)),
            if (_error != null)
              Positioned(
                left: 12,
                right: 12,
                top: 70,
                child: Material(
                  color: AppColors.red.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    textColor: Colors.white,
                    iconColor: Colors.white,
                    leading: const Icon(Icons.error_outline),
                    title: Text(_error!, style: const TextStyle(fontSize: 13)),
                    trailing: IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: () {
                        setState(() => _error = null);
                        _ready = false;
                        web.loadFlutterAsset('assets/web/road.html');
                      },
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );

  Widget _topHud() {
    final light = _state['light'] as String?;
    final dist = (_state['lightDist'] as num?)?.round();
    final meters = (_state['meters'] as num? ?? 0).toDouble();
    final goal = (_state['goal'] as num? ?? 1110).toDouble();
    final score = (_state['score'] as num? ?? 100).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(children: [
          _roundBtn(Icons.arrow_back_rounded, '뒤로', () => Navigator.maybePop(context)),
          const SizedBox(width: 8),
          _roundBtn(Icons.refresh_rounded, '다시 시작', _restart),
          const SizedBox(width: 10),
          Expanded(
            child: _glass(Row(children: [
              const Icon(Icons.flag_rounded, size: 16, color: AppColors.sky),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: (meters / goal).clamp(0, 1), minHeight: 6),
                ),
              ),
              const SizedBox(width: 8),
              Text('${meters.round()} / ${goal.round()} m',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ])),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: light != null && dist != null && dist < 120
                ? _TrafficLight(light: light, dist: dist, key: const ValueKey('tl'))
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
          _glass(Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.verified_rounded, size: 16, color: AppColors.scoreColor(score)),
            const SizedBox(width: 4),
            Text('$score', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ])),
          const SizedBox(width: 8),
          _roundBtn(_weather.kind.icon, '날씨', () => setState(() => _showWeather = !_showWeather),
              color: _weather.kind.color),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: _showWeather
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: WeatherPanel(
                      compact: true,
                      city: _city,
                      weather: _weather,
                      loading: _loadingWeather,
                      onCity: _loadWeather,
                      onRefresh: () => _loadWeather(_city),
                      onManual: (k) => _applyWeather(Weather(k, '', '수동 선택')),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }

  Widget _glass(Widget child) => Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.navy.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: child,
      );

  Widget _roundBtn(IconData icon, String tip, VoidCallback onTap, {Color color = Colors.white}) => Tooltip(
        message: tip,
        child: Material(
          color: AppColors.navy.withValues(alpha: 0.72),
          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: color)),
          ),
        ),
      );

  Widget _resultCard(Map<String, dynamic> r) => Padding(
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.blue.withValues(alpha: 0.5)),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  ScoreRing(score: r['score'] as int, size: 112, caption: 'AI 평가'),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('주행 완료',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text('${r['seconds']}초 · ${r['meters']}m · ${_weather.kind.label}',
                          style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        _stat('충돌', r['collisions']),
                        _stat('신호위반', r['redLights']),
                        _stat('차선이탈', r['laneDepartures']),
                        _stat('지시등 미사용', r['unsignaledChanges']),
                      ]),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 150),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: _feedback == null
                      ? const Row(mainAxisSize: MainAxisSize.min, children: [
                          SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 8),
                          Text('AI 피드백 생성 중...', style: TextStyle(color: AppColors.muted)),
                        ])
                      : SingleChildScrollView(
                          child: Text(_feedback!,
                              style: const TextStyle(fontSize: 13, color: AppColors.text, height: 1.45))),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(onPressed: _restart, icon: const Icon(Icons.refresh), label: const Text('다시 시작')),
              ]),
            ),
          ),
        ),
      );

  Widget _stat(String label, Object? v) {
    final n = (v as num?)?.toInt() ?? 0;
    final c = n == 0 ? AppColors.green : AppColors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
      child: Text('$label $n', style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class _TrafficLight extends StatelessWidget {
  final String light;
  final int dist;
  const _TrafficLight({super.key, required this.light, required this.dist});

  @override
  Widget build(BuildContext context) {
    Widget lamp(String k, Color c) {
      final on = light == k;
      return Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? c : c.withValues(alpha: 0.18),
          boxShadow: on ? [BoxShadow(color: c, blurRadius: 10)] : null,
        ),
      );
    }

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        lamp('red', AppColors.red),
        lamp('yellow', AppColors.amber),
        lamp('green', AppColors.green),
        const SizedBox(width: 8),
        Text('${dist}m', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}
