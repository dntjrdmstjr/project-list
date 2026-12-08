import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';
import '../core/records.dart';

/// 주행 결과 → 한국어 피드백. Gemini 실패 시 규칙 기반 피드백으로 대체.
class CoachService {
  static Future<String> evaluate(DriveRecord r) async => await _gemini(r) ?? localFeedback(r);

  /// 기록을 먼저 저장(로컬 평가)한 뒤 AI 평가가 오면 갱신.
  static Future<DriveRecord> saveAndEvaluate(DriveRecord r) async {
    r.evaluation = localFeedback(r);
    await RecordStore.add(r);
    final ai = await _gemini(r);
    if (ai != null) {
      r.evaluation = ai;
      await RecordStore.update(r);
    }
    return r;
  }

  static Future<String?> _gemini(DriveRecord r) async {
    if (AppConfig.geminiKey.isEmpty) return null;
    try {
      final uri = Uri.https('generativelanguage.googleapis.com',
          '/v1beta/models/${AppConfig.geminiModel}:generateContent');
      final body = {
        'systemInstruction': {
          'parts': [
            {
              'text': '당신은 친절한 한국 운전 강사입니다. 초보 운전자의 시뮬레이터 연습 결과를 보고 '
                  '한국어로 피드백하세요. 형식: "총평:" 1문장, "개선 방법:" 2~3개 항목, "추천 연습:" 1~2개 항목. '
                  '전체 8줄 이내, 마크다운 기호(*, #) 없이 작성.'
            }
          ]
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': '연습 결과(JSON): ${jsonEncode(r.toJson()..remove('evaluation'))}'}
            ]
          }
        ],
        'generationConfig': {'temperature': 0.6, 'maxOutputTokens': 1024},
      };
      final res = await http
          .post(uri,
              headers: {'Content-Type': 'application/json', 'x-goog-api-key': AppConfig.geminiKey},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return null;
      final parts = (jsonDecode(res.body)['candidates'] as List).first['content']['parts'] as List;
      final text = parts.map((p) => p['text'] ?? '').join().trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  static String localFeedback(DriveRecord r) {
    final s = r.stats;
    final tips = <String>[];
    final drills = <String>{};
    if ((s['collisions'] ?? 0) > 0) {
      tips.add('충돌 ${s['collisions']}회: 장애물 근처에서는 10km/h 이하로 서행하고 미리 브레이크를 준비하세요.');
      drills.add(r.mode.contains('주차') ? '2D 후진 주차 반복' : '3D 도로주행 저속 회피 연습');
    }
    if ((s['redLights'] ?? 0) > 0) {
      tips.add('신호 위반 ${s['redLights']}회: 황색 신호가 보이면 감속해 정지선 앞에 멈추세요.');
      drills.add('3D 도로주행 신호 정지 연습');
    }
    if ((s['laneDepartures'] ?? 0) + (s['unsignaledChanges'] ?? 0) > 0) {
      tips.add('차선 관련 감점: 핸들은 조금씩 돌리고, 차로 변경 전 방향지시등을 먼저 켜세요.');
      drills.add('기본 조작(방향지시등·핸들) 복습');
    }
    if (r.mode.contains('주차') && r.success != true) {
      tips.add('주차 미완료: 칸 안에서 완전히 정지한 뒤 P 기어로 마무리하세요.');
      drills.add('2D 직각 주차');
    }
    if (tips.isEmpty) tips.add('감점 요소 없이 안정적으로 주행했습니다. 속도를 조금 높여 시간을 단축해 보세요.');
    if (drills.isEmpty) drills.add('날씨(비·눈·안개)를 바꿔 3D 도로주행');
    return '총평: ${r.score}점, ${r.score >= 80 ? '잘했어요!' : '조금 더 연습이 필요해요.'}\n'
        '개선 방법:\n${tips.map((t) => '- $t').join('\n')}\n'
        '추천 연습:\n${drills.map((d) => '- $d').join('\n')}\n'
        '(오프라인 기본 피드백)';
  }
}
