import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';

enum WeatherKind {
  clear('맑음'),
  rain('비'),
  snow('눈'),
  fog('안개');

  final String label;
  const WeatherKind(this.label);
}

class Weather {
  final WeatherKind kind;
  final String city, description;
  final double? temp;
  final bool live; // false = 수동 선택/오프라인
  const Weather(this.kind, this.city, this.description, {this.temp, this.live = false});
}

class WeatherService {
  /// 도시명 검색(q=)은 deprecated → 좌표 기반 호출.
  static const cities = {
    '서울': (37.5665, 126.9780),
    '부산': (35.1796, 129.0756),
    '대구': (35.8714, 128.6014),
    '인천': (37.4563, 126.7052),
    '광주': (35.1595, 126.8526),
    '대전': (36.3504, 127.3845),
    '강릉': (37.7519, 128.8761),
    '제주': (33.4996, 126.5312),
  };

  /// OpenWeatherMap 조건 코드 → 주행 환경
  static WeatherKind kindFromCode(int id) => switch (id) {
        >= 200 && < 600 => WeatherKind.rain, // 뇌우·이슬비·비
        >= 600 && < 700 => WeatherKind.snow,
        >= 700 && < 800 => WeatherKind.fog, // 안개·박무·연무 등
        _ => WeatherKind.clear, // 800 맑음, 80x 구름
      };

  /// 실패 시 null (시뮬레이션은 계속 진행)
  static Future<Weather?> fetch(String city) async {
    final c = cities[city];
    if (AppConfig.weatherKey.isEmpty || c == null) return null;
    try {
      final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
        'lat': '${c.$1}',
        'lon': '${c.$2}',
        'appid': AppConfig.weatherKey,
        'units': 'metric',
        'lang': 'kr',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final w = (j['weather'] as List).first as Map<String, dynamic>;
      return Weather(kindFromCode(w['id'] as int), city, w['description'] as String,
          temp: (j['main']?['temp'] as num?)?.toDouble(), live: true);
    } catch (_) {
      return null;
    }
  }
}
