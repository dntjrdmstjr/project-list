/// 개발용 API 키: `flutter run --dart-define-from-file=config.json`
///
/// ⚠️ 주의: dart-define 값은 앱 바이너리에 그대로 포함되어 디컴파일로 추출할 수 있습니다.
/// 실제 배포 시에는 API 키를 앱에 넣지 말고, 자체 서버(프록시)에서 키를 보관한 채
/// 서버가 OpenWeatherMap/Gemini를 호출하도록 구현해야 합니다.
class AppConfig {
  static const weatherKey = String.fromEnvironment('OPENWEATHER_API_KEY');
  static const geminiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const geminiModel = String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-3.5-flash-lite');
}
