import 'package:flutter/material.dart';
import '../core/records.dart';
import '../services/coach_service.dart';
import '../theme.dart';
import '../widgets/charts.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});
  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  late Future<List<DriveRecord>> _future = RecordStore.load();

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined, color: AppColors.red),
        title: const Text('기록 삭제'),
        content: const Text('모든 운전 기록을 삭제할까요?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await RecordStore.clear();
      setState(() => _future = RecordStore.load());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('운전 기록'), actions: [
          IconButton(tooltip: '기록 삭제', onPressed: _clear, icon: const Icon(Icons.delete_outline)),
        ]),
        body: FutureBuilder(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            if (list.isEmpty) {
              return const Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.route_outlined, size: 64, color: AppColors.border),
                  SizedBox(height: 12),
                  Text('아직 기록이 없습니다.\n연습을 완료하면 자동 저장됩니다.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.5)),
                ]),
              );
            }
            return _content(list);
          },
        ),
      );

  Widget _content(List<DriveRecord> list) {
    final sum = RecordStore.summary(list);
    final km = list.fold(0.0, (a, r) => a + r.meters) / 1000;
    final recent = list.take(12).toList().reversed.map((r) => r.score).toList();
    // 모드별 평균 점수
    final byMode = <String, List<int>>{};
    for (final r in list) {
      byMode.putIfAbsent(r.mode, () => []).add(r.score);
    }
    // 위반 항목 합계
    int total(String k) => list.fold(0, (a, r) => a + (r.stats[k] ?? 0));
    final violations = [
      ('충돌', total('collisions').toDouble(), AppColors.red),
      ('신호 위반', total('redLights').toDouble(), AppColors.amber),
      ('차선 이탈', total('laneDepartures').toDouble(), const Color(0xFF8B5CF6)),
      ('지시등 미사용', total('unsignaledChanges').toDouble(), AppColors.cyan),
    ];
    final maxV = violations.map((v) => v.$2).fold(0.0, (a, b) => a > b ? a : b);

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      _card(
        gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), AppColors.card]),
        child: Row(children: [
          ScoreRing(score: sum.avg.round(), size: 104, caption: '평균 점수'),
          const SizedBox(width: 18),
          Expanded(
            child: Column(children: [
              Row(children: [_stat('연습 횟수', '${list.length}회'), _stat('최고 점수', '${sum.best}')]),
              const SizedBox(height: 12),
              Row(children: [
                _stat('총 거리', '${km.toStringAsFixed(2)}km'),
                _stat('성공률', '${(list.where((r) => r.success != false).length * 100 / list.length).round()}%'),
              ]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      _card(
        title: '점수 추이 (최근 ${recent.length}회)',
        icon: Icons.show_chart,
        child: SizedBox(height: 150, child: ScoreLineChart(scores: recent)),
      ),
      const SizedBox(height: 14),
      _card(
        title: '코스별 평균 점수',
        icon: Icons.bar_chart_rounded,
        child: HBarChart(
          max: 100,
          format: (v) => v.toStringAsFixed(0),
          bars: [
            for (final e in byMode.entries)
              (e.key, e.value.reduce((a, b) => a + b) / e.value.length, AppColors.blue),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _card(
        title: '누적 위반 항목',
        icon: Icons.report_gmailerrorred_outlined,
        child: HBarChart(max: maxV, format: (v) => '${v.round()}회', bars: violations),
      ),
      const SizedBox(height: 18),
      const Padding(
        padding: EdgeInsets.only(left: 4, bottom: 8),
        child: Text('전체 기록', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
      ),
      for (final r in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _showEvaluation(r),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  ScoreRing(score: r.score, size: 52, caption: ''),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(r.mode,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                        if (r.weather.isNotEmpty) ...[const SizedBox(width: 6), _tag(r.weather)],
                        if (r.success == false) ...[const SizedBox(width: 6), _tag('미완료', AppColors.amber)],
                      ]),
                      const SizedBox(height: 2),
                      Text('${_fmt(r.date)} · ${r.seconds}초 · ${r.meters.round()}m',
                          style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      Text(r.note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ]),
                  ),
                  const Icon(Icons.auto_awesome, color: AppColors.sky, size: 20),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _card({required Widget child, String? title, IconData? icon, Gradient? gradient}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: gradient == null ? AppColors.card : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) ...[
            Row(children: [
              Icon(icon, size: 18, color: AppColors.sky),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
            ]),
            const SizedBox(height: 12),
          ],
          child,
        ]),
      );

  Widget _tag(String t, [Color c = AppColors.sky]) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: TextStyle(fontSize: 10.5, color: c, fontWeight: FontWeight.w700)),
      );

  void _showEvaluation(DriveRecord r) {
    var busy = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ScoreRing(score: r.score, size: 92, caption: 'AI 평가'),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.mode, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('${_fmt(r.date)} · ${r.seconds}초 · ${r.meters.round()}m',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    Text(r.note, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: busy
                      ? const Row(key: ValueKey('busy'), children: [
                          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 8),
                          Text('AI 코치가 분석 중...', style: TextStyle(color: AppColors.muted)),
                        ])
                      : Text(r.evaluation.isEmpty ? '평가 결과가 없습니다.' : r.evaluation,
                          key: ValueKey(r.evaluation), style: const TextStyle(color: AppColors.text, height: 1.5)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          set(() => busy = true);
                          r.evaluation = await CoachService.evaluate(r);
                          await RecordStore.update(r);
                          if (c.mounted) set(() => busy = false);
                        },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('AI 피드백 다시 받기'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      );

  String _fmt(DateTime d) =>
      '${d.month}/${d.day} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
