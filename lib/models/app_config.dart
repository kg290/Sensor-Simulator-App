/// Configuration model for the app
class AppConfig {
  String targetIp;
  int targetPort;
  int gyroSamplingRateHz;
  double gyroSensitivity;
  int emgSampleRate;
  int eogSampleRate;
  int sipPuffSampleRate;

  AppConfig({
    this.targetIp = '127.0.0.1',
    this.targetPort = 5000,
    this.gyroSamplingRateHz = 50,
    this.gyroSensitivity = 1.0,
    this.emgSampleRate = 250,
    this.eogSampleRate = 256,
    this.sipPuffSampleRate = 100,
  });

  AppConfig copyWith({
    String? targetIp,
    int? targetPort,
    int? gyroSamplingRateHz,
    double? gyroSensitivity,
    int? emgSampleRate,
    int? eogSampleRate,
    int? sipPuffSampleRate,
  }) {
    return AppConfig(
      targetIp: targetIp ?? this.targetIp,
      targetPort: targetPort ?? this.targetPort,
      gyroSamplingRateHz: gyroSamplingRateHz ?? this.gyroSamplingRateHz,
      gyroSensitivity: gyroSensitivity ?? this.gyroSensitivity,
      emgSampleRate: emgSampleRate ?? this.emgSampleRate,
      eogSampleRate: eogSampleRate ?? this.eogSampleRate,
      sipPuffSampleRate: sipPuffSampleRate ?? this.sipPuffSampleRate,
    );
  }

  Map<String, dynamic> toJson() => {
    'targetIp': targetIp,
    'targetPort': targetPort,
    'gyroSamplingRateHz': gyroSamplingRateHz,
    'gyroSensitivity': gyroSensitivity,
    'emgSampleRate': emgSampleRate,
    'eogSampleRate': eogSampleRate,
    'sipPuffSampleRate': sipPuffSampleRate,
  };

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      targetIp: json['targetIp'] as String? ?? '127.0.0.1',
      targetPort: json['targetPort'] as int? ?? 5000,
      gyroSamplingRateHz: json['gyroSamplingRateHz'] as int? ?? 50,
      gyroSensitivity: (json['gyroSensitivity'] as num?)?.toDouble() ?? 1.0,
      emgSampleRate: json['emgSampleRate'] as int? ?? 250,
      eogSampleRate: json['eogSampleRate'] as int? ?? 256,
      sipPuffSampleRate: json['sipPuffSampleRate'] as int? ?? 100,
    );
  }
}
