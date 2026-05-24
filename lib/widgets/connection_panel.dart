import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/tcp_service.dart';

/// Connection control widget
class ConnectionPanel extends StatefulWidget {
  const ConnectionPanel({super.key});

  @override
  State<ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends State<ConnectionPanel> {
  late TextEditingController _ipController;
  late TextEditingController _portController;

  @override
  void initState() {
    super.initState();
    // Use defaults directly to avoid any initialization race conditions
    _ipController = TextEditingController(text: '127.0.0.1');
    _portController = TextEditingController(text: '5000');
    
    // Update from config after widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final config = context.read<AppProvider>().config;
      if (_ipController.text != config.targetIp) {
        _ipController.text = config.targetIp;
      }
      if (_portController.text != config.targetPort.toString()) {
        _portController.text = config.targetPort.toString();
      }
    });
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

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
                    Icon(Icons.wifi, color: _getStatusColor(provider.connectionState)),
                    SizedBox(width: 8),
                    Text(
                      'Connection',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Spacer(),
                    _StatusBadge(state: provider.connectionState),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _ipController,
                        decoration: InputDecoration(
                          labelText: 'IP Address',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        enabled: !provider.isConnected,
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _portController,
                        decoration: InputDecoration(
                          labelText: 'Port',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                        enabled: !provider.isConnected,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: provider.isConnected 
                          ? null 
                          : () async {
                              await provider.updateConfig(
                                targetIp: _ipController.text,
                                targetPort: int.tryParse(_portController.text) ?? 5000,
                              );
                              provider.connect();
                            },
                        icon: Icon(Icons.link),
                        label: Text('Connect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: provider.isConnected 
                          ? () => provider.disconnect()
                          : null,
                        icon: Icon(Icons.link_off),
                        label: Text('Disconnect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (provider.connectionError.isNotEmpty && 
                    provider.connectionState == TcpConnectionState.error)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.connectionError,
                          style: TextStyle(color: Colors.red[700], fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _getStatusColor(TcpConnectionState state) {
    switch (state) {
      case TcpConnectionState.connected:
        return Colors.green;
      case TcpConnectionState.connecting:
      case TcpConnectionState.reconnecting:
        return Colors.orange;
      case TcpConnectionState.error:
        return Colors.red;
      case TcpConnectionState.disconnected:
        return Colors.grey;
    }
  }
}

class _StatusBadge extends StatelessWidget {
  final TcpConnectionState state;

  const _StatusBadge({required this.state});

  @override
  Widget build(BuildContext context) {
    Color color;
    String text;
    
    switch (state) {
      case TcpConnectionState.connected:
        color = Colors.green;
        text = 'Connected';
        break;
      case TcpConnectionState.connecting:
        color = Colors.orange;
        text = 'Connecting...';
        break;
      case TcpConnectionState.reconnecting:
        color = Colors.orange;
        text = 'Reconnecting...';
        break;
      case TcpConnectionState.error:
        color = Colors.red;
        text = 'Error';
        break;
      case TcpConnectionState.disconnected:
        color = Colors.grey;
        text = 'Disconnected';
        break;
    }
    
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }
}
