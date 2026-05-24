import 'dart:async';
import 'package:sensors_plus/sensors_plus.dart';
import '../models/sensor_data.dart';

/// Service for capturing real gyroscope data from the device
class GyroscopeService {
  StreamSubscription<GyroscopeEvent>? _subscription;
  final StreamController<GyroData> _controller = StreamController<GyroData>.broadcast();
  
  double _sensitivity = 1.0;
  double _baselineX = 0.0;
  double _baselineY = 0.0;
  double _baselineZ = 0.0;
  
  bool _isRunning = false;
  
  Stream<GyroData> get stream => _controller.stream;
  bool get isRunning => _isRunning;
  
  /// Start capturing gyroscope data
  void start({int samplingRateHz = 50, double sensitivity = 1.0}) {
    if (_isRunning) return;
    
    _sensitivity = sensitivity;
    _isRunning = true;
    
    // Calculate sampling period
    final Duration samplingPeriod = Duration(
      microseconds: (1000000 / samplingRateHz).round(),
    );
    
    _subscription = gyroscopeEventStream(
      samplingPeriod: samplingPeriod,
    ).listen((GyroscopeEvent event) {
      final gyroData = GyroData(
        x: (event.x - _baselineX) * _sensitivity,
        y: (event.y - _baselineY) * _sensitivity,
        z: (event.z - _baselineZ) * _sensitivity,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );
      _controller.add(gyroData);
    });
  }
  
  /// Stop capturing gyroscope data
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _isRunning = false;
  }
  
  /// Update sensitivity
  void setSensitivity(double sensitivity) {
    _sensitivity = sensitivity;
  }
  
  /// Reset baseline to current position
  Future<void> resetBaseline() async {
    // Capture current values as baseline
    final completer = Completer<void>();
    
    StreamSubscription<GyroscopeEvent>? tempSub;
    tempSub = gyroscopeEventStream().listen((event) {
      _baselineX = event.x;
      _baselineY = event.y;
      _baselineZ = event.z;
      tempSub?.cancel();
      completer.complete();
    });
    
    // Timeout after 500ms
    Future.delayed(Duration(milliseconds: 500), () {
      if (!completer.isCompleted) {
        tempSub?.cancel();
        completer.complete();
      }
    });
    
    return completer.future;
  }
  
  /// Dispose resources
  void dispose() {
    stop();
    _controller.close();
  }
}
