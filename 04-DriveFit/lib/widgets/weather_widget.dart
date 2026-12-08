import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../theme.dart';

extension WeatherKindUi on WeatherKind {
  IconData get icon => switch (this) {
        WeatherKind.clear => Icons.wb_sunny_rounded,
        WeatherKind.rain => Icons.water_drop_rounded,
        WeatherKind.snow => Icons.ac_unit_rounded,
        WeatherKind.fog => Icons.foggy,
      };

  Color get color => switch (this) {
        WeatherKind.clear => AppColors.amber,
        WeatherKind.rain => AppColors.sky,
        WeatherKind.snow => Colors.white,
        WeatherKind.fog => AppColors.muted,
      };

  String get tip => switch (this) {
        WeatherKind.clear => '시야가 좋아요. 기본기를 다지기 좋은 날씨입니다.',
        WeatherKind.rain => '노면이 미끄러워 제동 거리가 길어집니다. 차간거리를 넉넉히!',
        WeatherKind.snow => '급가속·급제동을 피하고 천천히 출발하세요.',
        WeatherKind.fog => '시야가 짧아요. 감속하고 전조등을 켜세요.',
      };
}

/// 실시간 날씨 위젯. [onManual]이 있으면 수동 날씨 선택 칩을 함께 표시.
class WeatherPanel extends StatelessWidget {
  final String city;
  final Weather weather;
  final bool loading;
  final ValueChanged<String> onCity;
  final VoidCallback onRefresh;
  final ValueChanged<WeatherKind>? onManual;
  final bool compact;

  const WeatherPanel({
    super.key,
    required this.city,
    required this.weather,
    required this.loading,
    required this.onCity,
    required this.onRefresh,
    this.onManual,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final k = weather.kind;
    final head = Row(children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Container(
          key: ValueKey(k),
          width: compact ? 34 : 48,
          height: compact ? 34 : 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [k.color.withValues(alpha: 0.35), k.color.withValues(alpha: 0.05)]),
          ),
          child: Icon(k.icon, color: k.color, size: compact ? 20 : 28),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (weather.live && weather.temp != null)
              Text('${weather.temp!.round()}°',
                  style: TextStyle(fontSize: compact ? 16 : 24, fontWeight: FontWeight.w800, color: Colors.white)),
            if (weather.live && weather.temp != null) const SizedBox(width: 6),
            Flexible(
              child: Text(weather.live ? weather.description : '${k.label} · ${weather.description}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.text, fontSize: compact ? 12 : 14, fontWeight: FontWeight.w600)),
            ),
          ]),
          Row(children: [
            Icon(weather.live ? Icons.sensors : Icons.cloud_off, size: 12, color: weather.live ? AppColors.green : AppColors.muted),
            const SizedBox(width: 4),
            Text(weather.live ? '실시간' : '오프라인', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ]),
      ),
      DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: city,
          isDense: true,
          dropdownColor: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(Icons.expand_more, color: AppColors.muted),
          style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
          items: [for (final c in WeatherService.cities.keys) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (c) => onCity(c!),
        ),
      ),
      IconButton(
        tooltip: '실시간 날씨',
        visualDensity: VisualDensity.compact,
        onPressed: loading ? null : onRefresh,
        icon: loading
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh_rounded, color: AppColors.sky),
      ),
    ]);

    return Container(
      padding: EdgeInsets.all(compact ? 10 : 16),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: compact ? 0.88 : 1),
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        head,
        if (!compact) ...[
          const SizedBox(height: 10),
          Text(k.tip, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
        ],
        if (onManual != null) ...[
          SizedBox(height: compact ? 6 : 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in WeatherKind.values)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
                avatar: Icon(m.icon, size: 16, color: weather.kind == m ? Colors.white : m.color),
                label: Text(m.label),
                selected: weather.kind == m,
                onSelected: (_) => onManual!(m),
              ),
          ]),
        ],
      ]),
    );
  }
}

/// 홈 화면용: 스스로 날씨를 불러오는 위젯 (실패 시 오프라인 표시).
class LiveWeatherCard extends StatefulWidget {
  const LiveWeatherCard({super.key});
  @override
  State<LiveWeatherCard> createState() => _LiveWeatherCardState();
}

class _LiveWeatherCardState extends State<LiveWeatherCard> {
  String _city = '서울';
  Weather _weather = const Weather(WeatherKind.clear, '', '날씨 정보 없음');
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load(_city);
  }

  Future<void> _load(String city) async {
    setState(() {
      _city = city;
      _loading = true;
    });
    final w = await WeatherService.fetch(city);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _weather = w ?? const Weather(WeatherKind.clear, '', 'API 연결 안 됨');
    });
  }

  @override
  Widget build(BuildContext context) => WeatherPanel(
        city: _city,
        weather: _weather,
        loading: _loading,
        onCity: _load,
        onRefresh: () => _load(_city),
      );
}
