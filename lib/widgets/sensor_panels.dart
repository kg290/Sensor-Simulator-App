import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/sensor_data.dart';

/// EMG Control Panel Widget
class EmgPanel extends StatelessWidget {
  const EmgPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fitness_center, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'EMG (Muscle)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _EmgButton(
                  action: EmgAction.moveUp,
                  label: '↑ Up → TAB',
                  color: Colors.orange,
                ),
                _EmgButton(
                  action: EmgAction.moveDown,
                  label: '↓ Down → ENTER',
                  color: Colors.orange,
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _EmgButton(
                  action: EmgAction.moveLeft,
                  label: '← Left → SHIFT+TAB',
                  color: Colors.orange,
                ),
                _EmgButton(
                  action: EmgAction.moveRight,
                  label: '→ Right → Arrow Down',
                  color: Colors.orange,
                ),
              ],
            ),
            SizedBox(height: 8),
            Center(
              child: _EmgButton(
                action: EmgAction.strongContraction,
                label: '💪 Strong → Arrow Up',
                color: Colors.deepOrange,
                wide: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmgButton extends StatelessWidget {
  final EmgAction action;
  final String label;
  final Color color;
  final bool wide;

  const _EmgButton({
    required this.action,
    required this.label,
    required this.color,
    this.wide = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: wide ? 160 : 130,
      child: ElevatedButton(
        onPressed: () {
          context.read<AppProvider>().sendEmgEvent(action);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 12),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Eye tracker control panel widget
class EogPanel extends StatelessWidget {
  const EogPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.remove_red_eye, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'Eye Tracker',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 12),
            Center(
              child: _EogButton(
                action: EogAction.lookUp,
                label: '↑ Look Up → Cursor Up',
                color: Colors.blue,
              ),
            ),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _EogButton(
                  action: EogAction.lookLeft,
                  label: '← Left → Cursor Left',
                  color: Colors.blue,
                ),
                _EogButton(
                  action: EogAction.blink,
                  label: '👁 Blink → Left Click',
                  color: Colors.indigo,
                ),
                _EogButton(
                  action: EogAction.lookRight,
                  label: '→ Right → Cursor Right',
                  color: Colors.blue,
                ),
              ],
            ),
            SizedBox(height: 8),
            Center(
              child: _EogButton(
                action: EogAction.lookDown,
                label: '↓ Look Down → Cursor Down',
                color: Colors.blue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EogButton extends StatefulWidget {
  final EogAction action;
  final String label;
  final Color color;

  const _EogButton({
    required this.action,
    required this.label,
    required this.color,
  });

  @override
  State<_EogButton> createState() => _EogButtonState();
}

class _EogButtonState extends State<_EogButton> {
  Timer? _holdTimer;

  bool get _isDirectional =>
      widget.action == EogAction.lookLeft ||
      widget.action == EogAction.lookRight ||
      widget.action == EogAction.lookUp ||
      widget.action == EogAction.lookDown;

  void _startHold() {
    final provider = context.read<AppProvider>();

    provider.sendEogEvent(widget.action);

    if (!_isDirectional) return;

    _holdTimer?.cancel();
    _holdTimer = Timer.periodic(const Duration(milliseconds: 20), (_) {
      if (!mounted) return;
      provider.sendEogEvent(widget.action);
    });
  }

  void _stopHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  @override
  void dispose() {
    _stopHold();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: GestureDetector(
        onTapDown: (_) => _startHold(),
        onTapUp: (_) => _stopHold(),
        onTapCancel: _stopHold,
        child: ElevatedButton(
          onPressed: () {},
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.color,
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(vertical: 12),
          ),
          child: Text(widget.label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// Sip and Puff Control Panel Widget
class SipPuffPanel extends StatelessWidget {
  const SipPuffPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.air, color: Colors.teal),
                SizedBox(width: 8),
                Text(
                  'Sip & Puff',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _SipPuffButton(
                  action: SipPuffAction.sip,
                  label: '💨 Sip\n→ TAB',
                  color: Colors.teal,
                ),
                _SipPuffButton(
                  action: SipPuffAction.puff,
                  label: '💨 Puff\n→ ENTER',
                  color: Colors.cyan,
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _SipPuffButton(
                  action: SipPuffAction.doubleSip,
                  label: '💨💨 Double Sip\n→ SPACE',
                  color: Colors.teal.shade700,
                ),
                _SipPuffButton(
                  action: SipPuffAction.doublePuff,
                  label: '💨💨 Double Puff\n→ SHIFT+TAB',
                  color: Colors.cyan.shade700,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SipPuffButton extends StatelessWidget {
  final SipPuffAction action;
  final String label;
  final Color color;

  const _SipPuffButton({
    required this.action,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 70,
      child: ElevatedButton(
        onPressed: () {
          context.read<AppProvider>().sendSipPuffEvent(action);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Gyroscope Display Widget
class GyroDisplay extends StatelessWidget {
  const GyroDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.screen_rotation, color: Colors.purple),
                    SizedBox(width: 8),
                    Text(
                      'Gyroscope',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Spacer(),
                    if (provider.isStreaming)
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('LIVE',
                            style:
                                TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Tilt Right → TAB | Tilt Left → SHIFT+TAB | Forward → ENTER | Back → SPACE',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
                SizedBox(height: 12),
                _AxisDisplay(
                    label: 'X', value: provider.gyroX, color: Colors.red),
                _AxisDisplay(
                    label: 'Y', value: provider.gyroY, color: Colors.green),
                _AxisDisplay(
                    label: 'Z', value: provider.gyroZ, color: Colors.blue),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AxisDisplay extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _AxisDisplay({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: (value.abs().clamp(0, 10) / 10),
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 80,
            child: Text(
              value.toStringAsFixed(3),
              style: TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
