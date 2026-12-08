import 'package:flutter/material.dart';
import '../core/records.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/weather_widget.dart';
import 'basic_controls_screen.dart';
import 'parking_screen.dart';
import 'road_screen.dart';
import 'records_screen.dart';

/// 하단 내비게이션(홈 / 기록)을 가진 앱 셸.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
              child: child,
            ),
          ),
          child: _tab == 0 ? const _HomeTab(key: ValueKey('home')) : const RecordsScreen(key: ValueKey('records')),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: '홈'),
            NavigationDestination(
                icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: '기록'),
          ],
        ),
      );
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({super.key});
  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  late Future<List<DriveRecord>> _records = _load();

  Future<List<DriveRecord>> _load() => RecordStore.load().catchError((_) => <DriveRecord>[]);

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) {
      if (mounted) {
        setState(() {
          _records = _load();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      ('기본 조작', '시동·기어·지시등·페달 익히기', Icons.tune_rounded, const Color(0xFF3B82F6), const BasicControlsScreen()),
      ('2D 주차', '위에서 보며 주차 칸에 넣기', Icons.local_parking_rounded, const Color(0xFF8B5CF6), const ParkingScreen()),
      ('3D 도로주행', '차선을 지키며 도로 달리기', Icons.add_road_rounded, const Color(0xFF06B6D4), const RoadScreen()),
      ('운전 기록', '연습 결과와 점수 확인', Icons.insights_rounded, const Color(0xFF22C55E), const RecordsScreen()),
    ];
    final wide = MediaQuery.sizeOf(context).width > 700;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          sliver: SliverToBoxAdapter(
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: AppColors.blueGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: AppColors.blue.withValues(alpha: 0.5), blurRadius: 16)],
                ),
                child: const Icon(Icons.speed_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Drive Fit',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5)),
                  Text('초보 운전자를 위한 단계별 연습', style: TextStyle(color: AppColors.muted, fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          sliver: SliverGrid.count(
            crossAxisCount: wide ? 4 : 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: wide ? 1.1 : 0.98,
            children: [
              for (var i = 0; i < items.length; i++)
                _MenuCard(
                  index: i,
                  title: items[i].$1,
                  subtitle: items[i].$2,
                  icon: items[i].$3,
                  accent: items[i].$4,
                  onTap: () => _open(items[i].$5),
                ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverList.list(children: [
            const _SectionTitle('오늘의 주행 날씨', Icons.cloud_outlined),
            const LiveWeatherCard(),
            const SizedBox(height: 16),
            const _SectionTitle('나의 주행 요약', Icons.query_stats),
            FutureBuilder(
              future: _records,
              builder: (context, snap) => _SummaryCard(snap.data ?? const []),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  const _SectionTitle(this.text, this.icon);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.sky),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
        ]),
      );
}

class _MenuCard extends StatelessWidget {
  final int index;
  final String title, subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  const _MenuCard(
      {required this.index,
      required this.title,
      required this.subtitle,
      required this.icon,
      required this.accent,
      required this.onTap});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + index * 90),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) =>
            Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 16), child: child)),
        child: Material(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent.withValues(alpha: 0.18), AppColors.card],
                ),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: accent, size: 26),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_outward_rounded, color: accent.withValues(alpha: 0.8), size: 20),
                ]),
                const Spacer(),
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 4),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.3)),
              ]),
            ),
          ),
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  final List<DriveRecord> list;
  const _SummaryCard(this.list);

  @override
  Widget build(BuildContext context) {
    final sum = RecordStore.summary(list);
    final km = list.fold(0.0, (a, r) => a + r.meters) / 1000;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), AppColors.card]),
        border: Border.all(color: AppColors.blue.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        ScoreRing(score: sum.avg.round(), size: 84, caption: '평균'),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(spacing: 20, runSpacing: 10, children: [
            _mini('연습', '${list.length}회'),
            _mini('최고 점수', '${sum.best}점'),
            _mini('총 거리', '${km.toStringAsFixed(2)}km'),
          ]),
        ),
      ]),
    );
  }

  Widget _mini(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
      ]);
}
