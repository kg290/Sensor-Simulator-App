import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../widgets/widgets.dart';

/// Main screen of the app
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('EDI Sensor Simulator'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: Icon(Icons.settings),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              ConnectionPanel(),
              SizedBox(height: 8),
              SensorSelector(),
              SizedBox(height: 8),
              StreamingControls(),
              SizedBox(height: 8),
              Consumer<AppProvider>(
                builder: (context, provider, _) {
                  switch (provider.selectedSensor) {
                    case ActiveSensor.gyroscope:
                      return const GyroDisplay();
                    case ActiveSensor.emg:
                      return const EmgPanel();
                    case ActiveSensor.eyeTracker:
                      return const EogPanel();
                    case ActiveSensor.sipPuff:
                      return const SipPuffPanel();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings screen
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late double _samplingRate;
  late double _sensitivity;

  @override
  void initState() {
    super.initState();
    final config = context.read<AppProvider>().config;
    _samplingRate = config.gyroSamplingRateHz.toDouble();
    _sensitivity = config.gyroSensitivity;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Settings'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gyroscope Settings',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 16),
                      Text('Sampling Rate: ${_samplingRate.round()} Hz'),
                      Slider(
                        value: _samplingRate,
                        min: 10,
                        max: 100,
                        divisions: 9,
                        label: '${_samplingRate.round()} Hz',
                        onChanged: (value) {
                          setState(() => _samplingRate = value);
                        },
                        onChangeEnd: (value) {
                          provider.updateConfig(gyroSamplingRateHz: value.round());
                        },
                      ),
                      SizedBox(height: 16),
                      Text('Sensitivity: ${_sensitivity.toStringAsFixed(1)}x'),
                      Slider(
                        value: _sensitivity,
                        min: 0.1,
                        max: 3.0,
                        divisions: 29,
                        label: '${_sensitivity.toStringAsFixed(1)}x',
                        onChanged: (value) {
                          setState(() => _sensitivity = value);
                        },
                        onChangeEnd: (value) {
                          provider.setGyroSensitivity(value);
                        },
                      ),
                      SizedBox(height: 16),
                      Center(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await provider.resetGyroBaseline();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Gyroscope baseline reset')),
                            );
                          },
                          icon: Icon(Icons.refresh),
                          label: Text('Reset Baseline'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connection Info',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 16),
                      _InfoRow(label: 'Target IP', value: provider.config.targetIp),
                      _InfoRow(label: 'Target Port', value: provider.config.targetPort.toString()),
                      _InfoRow(label: 'Status', value: provider.connectionStateText),
                      SizedBox(height: 16),
                      Text(
                        'ADB Port Forwarding',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 8),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SelectableText(
                          'adb forward tcp:${provider.config.targetPort} tcp:${provider.config.targetPort}',
                          style: TextStyle(fontFamily: 'monospace'),
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Run this command on your PC to forward the port.',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Signal Sample Rates',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 16),
                      _InfoRow(label: 'EMG', value: '${provider.config.emgSampleRate} Hz'),
                      _InfoRow(label: 'Eye Tracker', value: '${provider.config.eogSampleRate} Hz'),
                      _InfoRow(label: 'Sip-Puff', value: '${provider.config.sipPuffSampleRate} Hz'),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600])),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
