import 'package:flutter_test/flutter_test.dart';
import 'package:drive_fit/core/car_state.dart';
import 'package:drive_fit/main.dart';

void main() {
  testWidgets('홈 화면에 4개 메뉴 표시', (tester) async {
    await tester.pumpWidget(const DriveFitApp());
    for (final t in ['기본 조작', '2D 주차', '3D 도로주행', '운전 기록']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  test('브레이크 없이 시동 불가, D 기어 가속', () {
    final car = CarState()..toggleEngine();
    expect(car.engineOn, false);
    car
      ..setBrake(true)
      ..toggleEngine()
      ..setGear(Gear.d)
      ..setBrake(false)
      ..setThrottle(true);
    for (var i = 0; i < 30; i++) {
      car.tick(0.1);
    }
    expect(car.speed, greaterThan(20));
  });
}

