import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:drive_fit/core/car_state.dart';
import 'package:drive_fit/game/parking_game.dart';

void main() {
  test('최소 회전 반경 약 3.9m', () {
    final car = CarState()..setSteering(1);
    expect(car.turnRadius, closeTo(3.86, 0.05));
  });

  test('후진 주차: 목표 칸에 앞이 통로 쪽, P 기어 정지 시 성공', () async {
    final car = CarState();
    final game = ParkingGame(car, Course.reverse);
    await game.onLoad();
    final t = game.target;
    car
      ..x = t.center.dx
      ..y = t.center.dy
      ..heading = pi;
    game.update(0.016);
    expect(game.phase, Phase.success);
    expect(game.score, greaterThan(90));
  });

  test('장애물 충돌 시 위치 복원 및 충돌 횟수 증가', () async {
    final car = CarState();
    final game = ParkingGame(car, Course.perpendicular);
    await game.onLoad();
    final o = game.obstacles.first;
    car
      ..engineOn = true
      ..gear = Gear.d
      ..x = o.center.dx
      ..y = o.bottom + carL / 2 + 0.05
      ..heading = 0
      ..speed = 10;
    for (var i = 0; i < 10; i++) {
      game.update(0.05);
    }
    expect(game.hits, 1);
    expect(car.speed, lessThan(1));
  });
}

