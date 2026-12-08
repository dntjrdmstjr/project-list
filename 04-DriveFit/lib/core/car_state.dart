import 'dart:math';
import 'package:flutter/foundation.dart';

enum Gear { p, r, n, d }

enum Signal { none, left, right, hazard }

extension GearLabel on Gear {
  String get label => name.toUpperCase();
}

/// 모든 주행 화면이 공유하는 차량 상태 + 단순 물리.
class CarState extends ChangeNotifier {
  bool engineOn = false;
  Gear gear = Gear.p;
  Signal signal = Signal.none;
  double steering = 0; // -1(좌) ~ 1(우)
  bool throttle = false;
  bool brake = false;
  double speed = 0; // km/h, 후진은 음수
  double x = 0, y = 0, heading = 0; // 위치(m), 방향(rad, 0=위쪽)
  double distance = 0; // 누적 주행거리(m)
  String message = '시동 버튼을 눌러 주행을 시작하세요.';

  static const maxForward = 80.0, maxReverse = 15.0;
  static const wheelBase = 2.7, maxSteer = 35 * pi / 180;

  /// 앞바퀴 조향각(rad). 최소 회전 반경 = wheelBase / tan(maxSteer) ≈ 3.9m
  double get steerAngle => steering * maxSteer;
  double get turnRadius => steering.abs() < 0.01 ? double.infinity : wheelBase / tan(steerAngle.abs());

  void toggleEngine() {
    if (!engineOn && !brake) {
      _say('브레이크를 밟은 상태에서 시동을 거세요.');
      return;
    }
    if (engineOn && speed.abs() > 0.5) {
      _say('주행 중에는 시동을 끌 수 없습니다.');
      return;
    }
    if (engineOn && gear != Gear.p) {
      _say('P 기어에 놓은 뒤 시동을 끄세요.');
      return;
    }
    engineOn = !engineOn;
    _say(engineOn ? '시동 ON. 브레이크를 밟고 기어를 선택하세요.' : '시동 OFF');
  }

  void setGear(Gear g) {
    if (!engineOn) return _say('먼저 시동을 거세요.');
    if (!brake) return _say('기어 변경은 브레이크를 밟은 상태에서 하세요.');
    if (speed.abs() > 1 && (g == Gear.p || g == Gear.r || gear == Gear.r)) {
      return _say('완전히 정지한 후 ${g.label} 기어로 변경하세요.');
    }
    gear = g;
    _say('${g.label} 기어 선택');
  }

  void setSignal(Signal s) {
    signal = signal == s ? Signal.none : s;
    notifyListeners();
  }

  void setSteering(double v) {
    steering = v.clamp(-1.0, 1.0);
    notifyListeners();
  }

  void setThrottle(bool v) {
    throttle = v;
    notifyListeners();
  }

  void setBrake(bool v) {
    brake = v;
    notifyListeners();
  }

  void _say(String m) {
    message = m;
    notifyListeners();
  }

  void say(String m) => _say(m);

  /// 외부 시뮬레이터(WebView)가 계산한 속도 반영.
  void syncSpeed(double v) {
    if ((v - speed).abs() < 0.05) return;
    speed = v;
    notifyListeners();
  }

  Map<String, Object> toInput() => {
        'engine': engineOn,
        'gear': gear.label,
        'throttle': throttle,
        'brake': brake,
        'steer': steering,
        'signal': signal.name,
      };

  void reset({double x = 0, double y = 0, double heading = 0}) {
    this.x = x;
    this.y = y;
    this.heading = heading;
    speed = 0;
    steering = 0;
    distance = 0;
    gear = Gear.p;
    throttle = brake = false;
    signal = Signal.none;
    notifyListeners();
  }

  /// dt초 만큼 시뮬레이션 진행.
  void tick(double dt) {
    final canDrive = engineOn && (gear == Gear.d || gear == Gear.r);
    final dir = gear == Gear.r ? -1.0 : 1.0;
    double a;
    bool slowing;
    if (brake || gear == Gear.p) {
      a = -(gear == Gear.p ? 60.0 : 30.0) * speed.sign;
      slowing = true;
    } else if (canDrive && throttle) {
      a = 12.0 * dir;
      slowing = false;
    } else if (canDrive && speed.abs() < 6) {
      a = 4.0 * dir; // 크리핑
      slowing = false;
    } else {
      a = -3.0 * speed.sign; // 구름 저항
      slowing = true;
    }
    var next = speed + a * dt;
    if (slowing && next.sign != speed.sign) next = 0;
    speed = next.clamp(-maxReverse, maxForward);
    final ms = speed / 3.6;
    heading += ms * dt * tan(steerAngle) / wheelBase; // 자전거 모델
    x += sin(heading) * ms * dt;
    y -= cos(heading) * ms * dt;
    distance += ms.abs() * dt;
    notifyListeners();
  }
}
