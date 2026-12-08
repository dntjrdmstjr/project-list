import 'package:drive_fit/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester t, String menu) async {
    await t.pumpWidget(const DriveFitApp());
    await t.tap(find.text(menu));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox()); // 타이머 정리
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('기본 조작: 브레이크+시동, D 기어, 가속', (t) async {
    await open(t, '기본 조작');
    await t.tap(find.text('시동'));
    await t.pump();
    expect(find.textContaining('브레이크를 밟은 상태에서 시동'), findsOneWidget);

    final brake = await t.startGesture(t.getCenter(find.text('브레이크')));
    await t.pump();
    await t.tap(find.text('시동'));
    await t.pump();
    expect(find.text('ON'), findsOneWidget);
    await t.tap(find.text('D'));
    await t.pump();
    await brake.up();

    final gas = await t.startGesture(t.getCenter(find.text('가속')));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await gas.up();
    expect(find.text('0'), findsNothing); // 속도계가 0이 아님
    await close(t);
  });

  testWidgets('2D 주차 화면 + 코스 전환 + 다시 시작', (t) async {
    await open(t, '2D 주차');
    expect(find.text('직각 주차'), findsOneWidget);
    await t.tap(find.text('후진 주차'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('후진 진입'), findsOneWidget);
    await t.tap(find.byTooltip('다시 시작'));
    await t.pump(const Duration(milliseconds: 100));
    await close(t);
  });

  testWidgets('운전 기록 화면 (빈 기록)', (t) async {
    await open(t, '운전 기록');
    await t.pumpAndSettle();
    expect(find.textContaining('아직 기록이 없습니다'), findsOneWidget);
  });
}
