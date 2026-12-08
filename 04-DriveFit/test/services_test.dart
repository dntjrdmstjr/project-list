import 'package:flutter_test/flutter_test.dart';
import 'package:drive_fit/core/records.dart';
import 'package:drive_fit/services/coach_service.dart';
import 'package:drive_fit/services/weather_service.dart';

void main() {
  test('OpenWeather 코드 → 주행 환경', () {
    expect(WeatherService.kindFromCode(800), WeatherKind.clear);
    expect(WeatherService.kindFromCode(501), WeatherKind.rain);
    expect(WeatherService.kindFromCode(601), WeatherKind.snow);
    expect(WeatherService.kindFromCode(741), WeatherKind.fog);
  });

  test('API 키 없음 → 날씨 null, 피드백은 로컬 대체', () async {
    expect(await WeatherService.fetch('서울'), isNull);
    final r = DriveRecord('3D 도로주행', DateTime(2026), 60, 1000, 65, '',
        stats: {'collisions': 1, 'redLights': 1});
    final f = await CoachService.evaluate(r);
    expect(f, contains('신호 위반'));
    expect(f, contains('추천 연습'));
  });

  test('평균/최고 점수', () {
    final list = [for (final s in [60, 90, 75]) DriveRecord('x', DateTime(2026), 1, 1, s, '')];
    final sum = RecordStore.summary(list);
    expect(sum.avg, 75);
    expect(sum.best, 90);
  });
}
