import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Main app state provider
class AppProvider extends ChangeNotifier {
  final SignalGenerator _signalGenerator = SignalGenerator();
  final GyroscopeService _gyroscopeService = GyroscopeService();
  final TcpService _tcpService = TcpService();
  final ConfigService _configService = ConfigService();

  AppConfig _config = AppConfig();
  ActiveSensor _selectedSensor = ActiveSensor.gyroscope;
  bool _isStreaming = false;
  TcpConnectionState _connectionState = TcpConnectionState.disconnected;

  double _gyroX = 0;
  double _gyroY = 0;
  double _gyroZ = 0;

  int _messagesSent = 0;
  int _messagesDropped = 0;

  StreamSubscription<GyroData>? _gyroSubscription;
  StreamSubscription<TcpConnectionState>? _connectionSubscription;
  Timer? _simulationTimer;

  GyroAction? _lastGyroAction;
  int _lastGyroActionTimestampMs = 0;
  bool _gyroRearmReady = true;
  double _smoothedGyroX = 0;
  double _smoothedGyroY = 0;
  GyroAction? _candidateGyroAction;
  int _candidateGyroStartMs = 0;

  EmgAction? _activeEmgAction;
  int _activeEmgActionUntilMs = 0;
  EogAction? _activeEyeTrackerAction;
  int _activeEyeTrackerActionUntilMs = 0;
  SipPuffAction? _activeSipPuffAction;
  int _activeSipPuffActionUntilMs = 0;

  AppConfig get config => _config;
  ActiveSensor get selectedSensor => _selectedSensor;
  bool get isStreaming => _isStreaming;
  TcpConnectionState get connectionState => _connectionState;
  bool get isConnected => _connectionState == TcpConnectionState.connected;
  double get gyroX => _gyroX;
  double get gyroY => _gyroY;
  double get gyroZ => _gyroZ;
  int get messagesSent => _messagesSent;
  int get messagesDropped => _messagesDropped;
  String get connectionError => _tcpService.lastError;

  String get connectionStateText {
    switch (_connectionState) {
      case TcpConnectionState.disconnected:
        return 'Disconnected';
      case TcpConnectionState.connecting:
        return 'Connecting...';
      case TcpConnectionState.connected:
        return 'Connected';
      case TcpConnectionState.reconnecting:
        return 'Reconnecting...';
      case TcpConnectionState.error:
        return 'Error';
    }
  }

  Future<void> init() async {
    _config = await _configService.loadConfig();

    _connectionSubscription = _tcpService.stateStream.listen((state) {
      _connectionState = state;
      notifyListeners();
    });

    notifyListeners();
  }

  Future<void> updateConfig({
    String? targetIp,
    int? targetPort,
    int? gyroSamplingRateHz,
    double? gyroSensitivity,
  }) async {
    _config = _config.copyWith(
      targetIp: targetIp,
      targetPort: targetPort,
      gyroSamplingRateHz: gyroSamplingRateHz,
      gyroSensitivity: gyroSensitivity,
    );
    await _configService.saveConfig(_config);
    notifyListeners();
  }

  void selectSensor(ActiveSensor sensor) {
    if (_selectedSensor == sensor) {
      return;
    }

    final bool restartStreaming = _isStreaming;
    if (restartStreaming) {
      stopStreaming();
    }

    _selectedSensor = sensor;
    notifyListeners();

    if (restartStreaming) {
      startStreaming();
    }
  }

  Future<bool> connect() async {
    return _tcpService.connect(_config.targetIp, _config.targetPort);
  }

  Future<void> disconnect() async {
    await _tcpService.disconnect();
  }

  void startStreaming() {
    if (_isStreaming) {
      return;
    }

    _isStreaming = true;
    _messagesSent = 0;
    _messagesDropped = 0;
    _resetGyroGestureState();

    switch (_selectedSensor) {
      case ActiveSensor.gyroscope:
        _startGyroscopeStreaming();
        break;
      case ActiveSensor.emg:
      case ActiveSensor.eyeTracker:
      case ActiveSensor.sipPuff:
        _startSimulatedStreaming();
        break;
    }

    notifyListeners();
  }

  void stopStreaming() {
    _isStreaming = false;
    _simulationTimer?.cancel();
    _simulationTimer = null;
    _gyroSubscription?.cancel();
    _gyroSubscription = null;
    _gyroscopeService.stop();
    _resetGyroGestureState();
    notifyListeners();
  }

  void _startGyroscopeStreaming() {
    _gyroscopeService.start(
      samplingRateHz: _config.gyroSamplingRateHz,
      sensitivity: _config.gyroSensitivity,
    );

    _gyroSubscription = _gyroscopeService.stream.listen((data) {
      _gyroX = data.payload['x'] as double;
      _gyroY = data.payload['y'] as double;
      _gyroZ = data.payload['z'] as double;

      _sendSensorPacket(data);
      _processGyroGestureAndSendCommand();
      notifyListeners();
    });
  }

  void _startSimulatedStreaming() {
    _simulationTimer?.cancel();
    _streamSelectedSimulation();
    _simulationTimer = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _streamSelectedSimulation(),
    );
  }

  void _streamSelectedSimulation() {
    if (!_isStreaming) {
      return;
    }

    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    SensorData? packet;

    switch (_selectedSensor) {
      case ActiveSensor.gyroscope:
        return;
      case ActiveSensor.emg:
        packet = _signalGenerator.generateContinuousEmgSignal(
          _activeEmgActionAt(nowMs),
          _config.emgSampleRate,
        );
        break;
      case ActiveSensor.eyeTracker:
        packet = _signalGenerator.generateContinuousEyeTrackerData(
          _activeEyeTrackerActionAt(nowMs),
          _config.eogSampleRate,
        );
        break;
      case ActiveSensor.sipPuff:
        packet = _signalGenerator.generateContinuousSipPuffSignal(
          _activeSipPuffActionAt(nowMs),
          _config.sipPuffSampleRate,
        );
        break;
    }

    if (packet != null) {
      _sendSensorPacket(packet);
      notifyListeners();
    }
  }

  bool _sendPrimaryCommand({
    required WindowsCommand command,
    required String sensorType,
    required String action,
  }) {
    final commandData = CommandData(
      command: command,
      sensorType: sensorType,
      action: action,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    final sent = _tcpService.send(commandData);
    if (sent) {
      _messagesSent++;
    } else {
      _messagesDropped++;
    }
    return sent;
  }

  void _sendSensorPacket(SensorData data) {
    if (_tcpService.send(data)) {
      _messagesSent++;
    } else {
      _messagesDropped++;
    }
  }

  void sendEmgEvent(EmgAction action) {
    final mapped = SensorCommandMapper.fromEmgAction(action);
    _sendPrimaryCommand(
      command: mapped,
      sensorType: SensorType.emg.name.toUpperCase(),
      action: action.name,
    );

    _activeEmgAction = action;
    _activeEmgActionUntilMs = DateTime.now().millisecondsSinceEpoch + 1200;
    notifyListeners();
  }

  void sendEogEvent(EogAction action) {
    final mapped = SensorCommandMapper.fromEogAction(action);
    _sendPrimaryCommand(
      command: mapped,
      sensorType: SensorType.eog.name.toUpperCase(),
      action: action.name,
    );

    _activeEyeTrackerAction = action;
    _activeEyeTrackerActionUntilMs = DateTime.now().millisecondsSinceEpoch +
        (action == EogAction.blink ? 350 : 900);
    notifyListeners();
  }

  void sendSipPuffEvent(SipPuffAction action) {
    final mapped = SensorCommandMapper.fromSipPuffAction(action);
    _sendPrimaryCommand(
      command: mapped,
      sensorType: SensorType.sipPuff.name.toUpperCase(),
      action: action.name,
    );

    _activeSipPuffAction = action;
    _activeSipPuffActionUntilMs = DateTime.now().millisecondsSinceEpoch + 900;
    notifyListeners();
  }

  void sendGyroAction(GyroAction action) {
    final mapped = SensorCommandMapper.fromGyroAction(action);
    _sendPrimaryCommand(
      command: mapped,
      sensorType: SensorType.gyro.name.toUpperCase(),
      action: action.name,
    );

    final gyroSnapshot = GyroData(
      x: _gyroX,
      y: _gyroY,
      z: _gyroZ,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      action: action.name,
    );
    _sendSensorPacket(gyroSnapshot);

    notifyListeners();
  }

  EmgAction? _activeEmgActionAt(int nowMs) {
    if (_activeEmgAction != null && nowMs <= _activeEmgActionUntilMs) {
      return _activeEmgAction;
    }
    _activeEmgAction = null;
    return null;
  }

  EogAction? _activeEyeTrackerActionAt(int nowMs) {
    if (_activeEyeTrackerAction != null &&
        nowMs <= _activeEyeTrackerActionUntilMs) {
      return _activeEyeTrackerAction;
    }
    _activeEyeTrackerAction = null;
    return null;
  }

  SipPuffAction? _activeSipPuffActionAt(int nowMs) {
    if (_activeSipPuffAction != null &&
        nowMs <= _activeSipPuffActionUntilMs) {
      return _activeSipPuffAction;
    }
    _activeSipPuffAction = null;
    return null;
  }

  void _resetGyroGestureState() {
    _lastGyroAction = null;
    _lastGyroActionTimestampMs = 0;
    _gyroRearmReady = true;
    _smoothedGyroX = 0;
    _smoothedGyroY = 0;
    _candidateGyroAction = null;
    _candidateGyroStartMs = 0;
  }

  void _processGyroGestureAndSendCommand() {
    const double smoothingAlpha = 0.28;
    const double triggerThresholdX = 1.08;
    const double triggerThresholdYForward = 0.92;
    const double triggerThresholdYBack = 0.90;
    const double neutralThreshold = 0.44;
    const double axisDominanceRatio = 1.06;
    const int holdMs = 95;
    const int cooldownMs = 780;

    final int nowMs = DateTime.now().millisecondsSinceEpoch;

    _smoothedGyroX =
        _smoothedGyroX + smoothingAlpha * (_gyroX - _smoothedGyroX);
    _smoothedGyroY =
        _smoothedGyroY + smoothingAlpha * (_gyroY - _smoothedGyroY);

    final double absX = _smoothedGyroX.abs();
    final double absY = _smoothedGyroY.abs();

    if (math.max(absX, absY) < neutralThreshold) {
      _gyroRearmReady = true;
      _lastGyroAction = null;
      _candidateGyroAction = null;
      _candidateGyroStartMs = 0;
      return;
    }

    if (!_gyroRearmReady) {
      return;
    }

    if (nowMs - _lastGyroActionTimestampMs < cooldownMs) {
      return;
    }

    GyroAction? instantAction;
    if (absX >= absY * axisDominanceRatio) {
      if (_smoothedGyroX >= triggerThresholdX) {
        instantAction = GyroAction.tiltRight;
      } else if (_smoothedGyroX <= -triggerThresholdX) {
        instantAction = GyroAction.tiltLeft;
      }
    } else if (absY >= absX * axisDominanceRatio) {
      if (_smoothedGyroY >= triggerThresholdYForward) {
        instantAction = GyroAction.forwardTilt;
      } else if (_smoothedGyroY <= -triggerThresholdYBack) {
        instantAction = GyroAction.backTilt;
      }
    }

    if (instantAction == null) {
      _candidateGyroAction = null;
      _candidateGyroStartMs = 0;
      return;
    }

    if (_candidateGyroAction != instantAction) {
      _candidateGyroAction = instantAction;
      _candidateGyroStartMs = nowMs;
      return;
    }

    if (nowMs - _candidateGyroStartMs < holdMs) {
      return;
    }

    if (_lastGyroAction == instantAction) {
      return;
    }

    _lastGyroAction = instantAction;
    _lastGyroActionTimestampMs = nowMs;
    _gyroRearmReady = false;
    _candidateGyroAction = null;
    _candidateGyroStartMs = 0;

    sendGyroAction(instantAction);
  }

  Future<void> resetGyroBaseline() async {
    await _gyroscopeService.resetBaseline();
  }

  void setGyroSensitivity(double sensitivity) {
    _gyroscopeService.setSensitivity(sensitivity);
    updateConfig(gyroSensitivity: sensitivity);
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    _gyroSubscription?.cancel();
    _connectionSubscription?.cancel();
    _gyroscopeService.dispose();
    _tcpService.dispose();
    super.dispose();
  }
}
