/// Generates continuous EMG, eye tracker, and sip-and-puff simulation data.
import 'dart:math';
import '../models/sensor_data.dart';

class SignalGenerator {
  final Random _random = Random();

  int _emgSampleIndex = 0;
  int _sipPuffSampleIndex = 0;
  double _eyeGazeX = 0.5;
  double _eyeGazeY = 0.5;
  double _eyePupilPhase = 0;

  static const double emgIdleNoise = 8.0;
  static const double emgPowerLineNoise = 3.0;
  static const double sipPuffIdleNoise = 2.5;
  static const double sipPuffPeakPressure = 70.0;

  double _gaussianNoise(double sigma) {
    double u1 = _random.nextDouble();
    double u2 = _random.nextDouble();
    while (u1 == 0) {
      u1 = _random.nextDouble();
    }
    return sigma * sqrt(-2.0 * log(u1)) * cos(2.0 * pi * u2);
  }

  int _windowSampleCount(int sampleRate, int windowMs) {
    return max(1, ((sampleRate * windowMs) / 1000).round());
  }

  EmgSignalData generateContinuousEmgSignal(
    EmgAction? action,
    int sampleRate, {
    int windowMs = 200,
  }) {
    final int numSamples = _windowSampleCount(sampleRate, windowMs);
    final List<double> samples = [];

    for (int i = 0; i < numSamples; i++) {
      final double t = _emgSampleIndex / sampleRate;

      double sample = _gaussianNoise(emgIdleNoise);
      sample += 6 * sin(2 * pi * 1.4 * t);
      sample += emgPowerLineNoise * sin(2 * pi * 50 * t);

      if (action != null) {
        double amplitude = 90;
        double carrierHz = 40;
        double envelopeHz = 1.8;

        switch (action) {
          case EmgAction.moveUp:
            amplitude = 120;
            carrierHz = 42;
            envelopeHz = 1.7;
            break;
          case EmgAction.moveDown:
            amplitude = 135;
            carrierHz = 45;
            envelopeHz = 1.9;
            break;
          case EmgAction.moveLeft:
            amplitude = 105;
            carrierHz = 34;
            envelopeHz = 1.5;
            break;
          case EmgAction.moveRight:
            amplitude = 115;
            carrierHz = 37;
            envelopeHz = 1.6;
            break;
          case EmgAction.strongContraction:
            amplitude = 220;
            carrierHz = 52;
            envelopeHz = 2.4;
            break;
        }

        final double envelope = 0.55 + 0.45 * sin(2 * pi * envelopeHz * t).abs();
        final double activationNoise = _gaussianNoise(0.95);
        final double activationCarrier = sin(2 * pi * carrierHz * t) * 0.4;
        sample += amplitude * envelope * (activationNoise + activationCarrier);
      }

      samples.add(sample);
      _emgSampleIndex++;
    }

    return EmgSignalData(
      action: action?.name ?? 'idle',
      samples: samples,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      sampleRate: sampleRate,
    );
  }

  EyeTrackerData generateContinuousEyeTrackerData(
    EogAction? action,
    int sampleRate, {
    int windowMs = 200,
  }) {
    final int numSamples = _windowSampleCount(sampleRate, windowMs);
    final List<Map<String, dynamic>> samples = [];

    double targetX = 0.5;
    double targetY = 0.5;

    switch (action) {
      case EogAction.lookLeft:
        targetX = 0.18;
        break;
      case EogAction.lookRight:
        targetX = 0.82;
        break;
      case EogAction.lookUp:
        targetY = 0.2;
        break;
      case EogAction.lookDown:
        targetY = 0.8;
        break;
      case EogAction.blink:
      case null:
        break;
    }

    for (int i = 0; i < numSamples; i++) {
      final bool blinkActive = action == EogAction.blink &&
          i >= (numSamples * 0.25).round() &&
          i <= (numSamples * 0.55).round();

      _eyeGazeX += (targetX - _eyeGazeX) * 0.28 + _gaussianNoise(0.0035);
      _eyeGazeY += (targetY - _eyeGazeY) * 0.28 + _gaussianNoise(0.0035);
      _eyeGazeX = _eyeGazeX.clamp(0.0, 1.0).toDouble();
      _eyeGazeY = _eyeGazeY.clamp(0.0, 1.0).toDouble();

      _eyePupilPhase += 0.11;
      final double pupilMm =
          3.3 + 0.18 * sin(_eyePupilPhase) + _gaussianNoise(0.03);

      samples.add({
        't_offset_ms': ((i * 1000) / sampleRate).round(),
        'gaze_x': _eyeGazeX,
        'gaze_y': _eyeGazeY,
        'blink': blinkActive ? 1 : 0,
        'valid': blinkActive ? 0 : 1,
        'pupil_mm': pupilMm.clamp(2.6, 4.4).toDouble(),
      });
    }

    return EyeTrackerData(
      action: action?.name ?? 'center',
      samples: samples,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      sampleRate: sampleRate,
    );
  }

  SipPuffSignalData generateContinuousSipPuffSignal(
    SipPuffAction? action,
    int sampleRate, {
    int windowMs = 200,
  }) {
    final int numSamples = _windowSampleCount(sampleRate, windowMs);
    final List<double> samples = List<double>.filled(numSamples, 0);

    for (int i = 0; i < numSamples; i++) {
      final double t = _sipPuffSampleIndex / sampleRate;

      double sample = _gaussianNoise(sipPuffIdleNoise);
      sample += 1.2 * sin(2 * pi * 0.35 * t);

      if (action != null) {
        final bool isSip =
            action == SipPuffAction.sip || action == SipPuffAction.doubleSip;
        final bool isDouble = action == SipPuffAction.doubleSip ||
            action == SipPuffAction.doublePuff;
        final double direction = isSip ? -1.0 : 1.0;
        final double phase = (i / max(1, numSamples - 1));
        final List<double> centers = isDouble ? [0.25, 0.62] : [0.42];

        for (final center in centers) {
          final double dt = (phase - center) / 0.11;
          sample += direction * sipPuffPeakPressure * exp(-0.5 * dt * dt);
        }
      }

      samples[i] = sample.clamp(-100, 100).toDouble();
      _sipPuffSampleIndex++;
    }

    return SipPuffSignalData(
      action: action?.name ?? 'idle',
      samples: samples,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      sampleRate: sampleRate,
    );
  }
}
