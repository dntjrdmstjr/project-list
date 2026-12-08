# Drive Fit

초보 운전자 교육용 Flutter 앱 (Android). 기본 조작 · 2D 주차(Flame) · 3D 도로주행(Three.js + WebView) · 운전 기록(SharedPreferences) · 실시간 날씨(OpenWeatherMap) · AI 피드백(Gemini).

## 1. API 키 설정 (개발용)

```bash
cp config.example.json config.json   # config.json은 .gitignore에 포함됨
```

`config.json`에 키 입력:

```json
{
  "OPENWEATHER_API_KEY": "...",
  "GEMINI_API_KEY": "...",
  "GEMINI_MODEL": "gemini-3.5-flash-lite"
}
```

- OpenWeatherMap: https://openweathermap.org/api (Current Weather, 무료 플랜)
- Gemini: https://aistudio.google.com 에서 API 키 발급

> ⚠️ **배포용 API 키는 반드시 서버에서 보호하세요.** `--dart-define` 값은 APK에 포함되어 디컴파일로 추출될 수 있습니다. 실제 배포 시에는 자체 서버(프록시)가 키를 보관하고 외부 API를 대신 호출하도록 구성해야 합니다.

키가 없거나 API 연결에 실패해도 시뮬레이션은 정상 동작합니다(날씨 수동 선택, 기본 피드백 사용).

## 2. 실행

```bash
flutter pub get
flutter run --dart-define-from-file=config.json      # 키 포함
flutter run                                          # 키 없이(오프라인 모드)
flutter analyze && flutter test                      # 정적 분석 + 테스트
```

## 3. APK 생성

```bash
flutter build apk --release --dart-define-from-file=config.json
# 결과: build/app/outputs/flutter-apk/app-release.apk
```

현재 release 빌드는 디버그 키로 서명됩니다(`android/app/build.gradle.kts`). 스토어 배포 시 별도 서명 키를 설정하세요.

### 빌드 시 SSL(PKIX) 오류가 나는 경우

백신의 HTTPS 검사(예: Avast Web/Mail Shield)가 Gradle 다운로드를 가로채면 `PKIX path building failed` 오류가 발생합니다. 백신의 HTTPS 검사를 끄거나, 백신 루트 인증서를 추가한 Java truststore를 지정해 빌드하세요.

```bash
export JAVA_TOOL_OPTIONS="-Djavax.net.ssl.trustStore=<cacerts 경로> -Djavax.net.ssl.trustStorePassword=changeit"
```
