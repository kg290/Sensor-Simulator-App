/// Sensor data models for the EDI Sensor App
import 'dart:convert';

enum SensorType { emg, eog, sipPuff, gyro, command }

enum SensorSource { simulation, sensor, mapping }

enum ActiveSensor { gyroscope, emg, eyeTracker, sipPuff }

enum EmgAction { moveUp, moveDown, moveLeft, moveRight, strongContraction }

enum EogAction { blink, lookLeft, lookRight, lookUp, lookDown }

enum SipPuffAction { sip, puff, doubleSip, doublePuff }

enum GyroAction { tiltLeft, tiltRight, forwardTilt, backTilt }

enum WindowsCommand {
  tab,
  shiftTab,
  enter,
  space,
  arrowUp,
  arrowDown,
  arrowLeft,
  arrowRight,
  cursorUp,
  cursorDown,
  cursorLeft,
  cursorRight,
  leftClick,
}

extension WindowsCommandWireName on WindowsCommand {
  String get wireName {
    switch (this) {
      case WindowsCommand.tab:
        return 'TAB';
      case WindowsCommand.shiftTab:
        return 'SHIFT_TAB';
      case WindowsCommand.enter:
        return 'ENTER';
      case WindowsCommand.space:
        return 'SPACE';
      case WindowsCommand.arrowUp:
        return 'ARROW_UP';
      case WindowsCommand.arrowDown:
        return 'ARROW_DOWN';
      case WindowsCommand.arrowLeft:
        return 'ARROW_LEFT';
      case WindowsCommand.arrowRight:
        return 'ARROW_RIGHT';
      case WindowsCommand.cursorUp:
        return 'CURSOR_UP';
      case WindowsCommand.cursorDown:
        return 'CURSOR_DOWN';
      case WindowsCommand.cursorLeft:
        return 'CURSOR_LEFT';
      case WindowsCommand.cursorRight:
        return 'CURSOR_RIGHT';
      case WindowsCommand.leftClick:
        return 'LEFT_CLICK';
    }
  }
}

extension ActiveSensorLabel on ActiveSensor {
  String get label {
    switch (this) {
      case ActiveSensor.gyroscope:
        return 'Gyroscope';
      case ActiveSensor.emg:
        return 'EMG';
      case ActiveSensor.eyeTracker:
        return 'Eye Tracker';
      case ActiveSensor.sipPuff:
        return 'Sip & Puff';
    }
  }
}

/// Centralized mapping from sensor actions to Windows keyboard commands.
class SensorCommandMapper {
  static WindowsCommand fromEmgAction(EmgAction action) {
    switch (action) {
      case EmgAction.moveUp:
        return WindowsCommand.tab;
      case EmgAction.moveDown:
        return WindowsCommand.enter;
      case EmgAction.moveLeft:
        return WindowsCommand.shiftTab;
      case EmgAction.moveRight:
        return WindowsCommand.arrowDown;
      case EmgAction.strongContraction:
        return WindowsCommand.arrowUp;
    }
  }

  static WindowsCommand fromEogAction(EogAction action) {
    switch (action) {
      case EogAction.lookUp:
        return WindowsCommand.cursorUp;
      case EogAction.lookDown:
        return WindowsCommand.cursorDown;
      case EogAction.lookLeft:
        return WindowsCommand.cursorLeft;
      case EogAction.lookRight:
        return WindowsCommand.cursorRight;
      case EogAction.blink:
        return WindowsCommand.leftClick;
    }
  }

  static WindowsCommand fromSipPuffAction(SipPuffAction action) {
    switch (action) {
      case SipPuffAction.sip:
        return WindowsCommand.tab;
      case SipPuffAction.puff:
        return WindowsCommand.enter;
      case SipPuffAction.doublePuff:
        return WindowsCommand.shiftTab;
      case SipPuffAction.doubleSip:
        return WindowsCommand.space;
    }
  }

  static WindowsCommand fromGyroAction(GyroAction action) {
    switch (action) {
      case GyroAction.tiltLeft:
        return WindowsCommand.shiftTab;
      case GyroAction.tiltRight:
        return WindowsCommand.tab;
      case GyroAction.forwardTilt:
        return WindowsCommand.enter;
      case GyroAction.backTilt:
        return WindowsCommand.space;
    }
  }
}

/// Base sensor data class
class SensorData {
  final SensorType type;
  final SensorSource source;
  final int timestamp;
  final Map<String, dynamic> payload;

  SensorData({
    required this.type,
    required this.source,
    required this.timestamp,
    required this.payload,
  });

  Map<String, dynamic> toJson() => {
        'type': type.name.toUpperCase(),
        'source': source.name.toUpperCase(),
        'timestamp': timestamp,
        'payload': payload,
      };

  String toJsonString() => '${jsonEncode(toJson())}\n';
}

/// Keyboard command output packet (primary control output).
class CommandData extends SensorData {
  CommandData({
    required WindowsCommand command,
    required String sensorType,
    required String action,
    required int timestamp,
  }) : super(
          type: SensorType.command,
          source: SensorSource.mapping,
          timestamp: timestamp,
          payload: {
            'command': command.wireName,
            'sensor_type': sensorType,
            'action': action,
          },
        );
}

/// Gyroscope data
class GyroData extends SensorData {
  GyroData({
    required double x,
    required double y,
    required double z,
    required int timestamp,
    String? action,
  }) : super(
          type: SensorType.gyro,
          source: SensorSource.sensor,
          timestamp: timestamp,
          payload: {
            if (action != null) 'action': action,
            'x': double.parse(x.toStringAsFixed(6)),
            'y': double.parse(y.toStringAsFixed(6)),
            'z': double.parse(z.toStringAsFixed(6)),
          },
        );
}

/// EMG Signal Data with realistic waveform
class EmgSignalData extends SensorData {
  EmgSignalData({
    required String action,
    required List<double> samples,
    required int timestamp,
    required int sampleRate,
  }) : super(
          type: SensorType.emg,
          source: SensorSource.simulation,
          timestamp: timestamp,
          payload: {
            'action': action,
            'samples':
                samples.map((s) => double.parse(s.toStringAsFixed(2))).toList(),
            'sample_rate': sampleRate,
            'unit': 'microvolts',
          },
        );
}

/// Eye tracker gaze data with realistic continuous samples
class EyeTrackerData extends SensorData {
  EyeTrackerData({
    required String action,
    required List<Map<String, dynamic>> samples,
    required int timestamp,
    required int sampleRate,
  }) : super(
          type: SensorType.eog,
          source: SensorSource.simulation,
          timestamp: timestamp,
          payload: {
            'action': action,
            'samples': samples
                .map(
                  (sample) => {
                    't_offset_ms': sample['t_offset_ms'],
                    'gaze_x': double.parse(
                      ((sample['gaze_x'] as num?) ?? 0).toStringAsFixed(4),
                    ),
                    'gaze_y': double.parse(
                      ((sample['gaze_y'] as num?) ?? 0).toStringAsFixed(4),
                    ),
                    'blink': sample['blink'] == true || sample['blink'] == 1
                        ? 1
                        : 0,
                    'valid': sample['valid'] == false || sample['valid'] == 0
                        ? 0
                        : 1,
                    'pupil_mm': double.parse(
                      ((sample['pupil_mm'] as num?) ?? 0).toStringAsFixed(3),
                    ),
                  },
                )
                .toList(),
            'sample_rate': sampleRate,
            'unit': 'normalized_screen',
          },
        );
}

/// Sip and Puff Signal Data
class SipPuffSignalData extends SensorData {
  SipPuffSignalData({
    required String action,
    required List<double> samples,
    required int timestamp,
    required int sampleRate,
  }) : super(
          type: SensorType.sipPuff,
          source: SensorSource.simulation,
          timestamp: timestamp,
          payload: {
            'action': action,
            'samples':
                samples.map((s) => double.parse(s.toStringAsFixed(2))).toList(),
            'sample_rate': sampleRate,
            'unit': 'pressure_units',
          },
        );
}
