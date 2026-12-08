import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class DriveRecord {
  final String id, mode, note;
  final DateTime date;
  final int seconds, score;
  final double meters;
  final bool? success; // 주차 성공 여부 등
  final Map<String, int> stats; // collisions, redLights, laneDepartures, unsignaledChanges
  final String weather;
  String evaluation; // AI/규칙 기반 평가 결과

  DriveRecord(this.mode, this.date, this.seconds, this.meters, this.score, this.note,
      {String? id, this.success, this.stats = const {}, this.weather = '', this.evaluation = ''})
      : id = id ?? '${date.microsecondsSinceEpoch}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': mode,
        'date': date.toIso8601String(),
        'seconds': seconds,
        'meters': meters,
        'score': score,
        'note': note,
        'success': success,
        'stats': stats,
        'weather': weather,
        'evaluation': evaluation,
      };

  factory DriveRecord.fromJson(Map<String, dynamic> j) => DriveRecord(
        j['mode'],
        DateTime.parse(j['date']),
        j['seconds'],
        (j['meters'] as num).toDouble(),
        j['score'],
        j['note'] ?? '',
        id: j['id'],
        success: j['success'],
        stats: Map<String, int>.from(j['stats'] ?? {}),
        weather: j['weather'] ?? '',
        evaluation: j['evaluation'] ?? '',
      );
}

class RecordStore {
  static const _key = 'drive_records';

  static Future<List<DriveRecord>> load() async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList(_key) ?? [])
        .map((s) => DriveRecord.fromJson(jsonDecode(s)))
        .toList()
        .reversed
        .toList();
  }

  static Future<void> _save(List<DriveRecord> newestFirst) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, newestFirst.reversed.map((r) => jsonEncode(r.toJson())).toList());
  }

  static Future<void> add(DriveRecord r) async => _save([r, ...await load()]);

  static Future<void> update(DriveRecord r) async =>
      _save([for (final x in await load()) x.id == r.id ? r : x]);

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);

  static ({double avg, int best}) summary(List<DriveRecord> list) => list.isEmpty
      ? (avg: 0, best: 0)
      : (avg: list.map((r) => r.score).reduce((a, b) => a + b) / list.length, best: list.map((r) => r.score).reduce(max));
}
