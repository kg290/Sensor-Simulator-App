import 'dart:async';
import 'dart:io';
import '../models/sensor_data.dart';

enum TcpConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// TCP Communication service for sending data to PC
class TcpService {
  Socket? _socket;
  TcpConnectionState _state = TcpConnectionState.disconnected;
  String _lastError = '';
  
  final StreamController<TcpConnectionState> _stateController = 
      StreamController<TcpConnectionState>.broadcast();
  
  Timer? _reconnectTimer;
  String _targetIp = '127.0.0.1';
  int _targetPort = 5000;
  final bool _autoReconnect = false; // Disabled by default - user controls reconnection
  
  Stream<TcpConnectionState> get stateStream => _stateController.stream;
  TcpConnectionState get state => _state;
  String get lastError => _lastError;
  bool get isConnected => _state == TcpConnectionState.connected;
  String get targetInfo => '$_targetIp:$_targetPort';
  
  void _setState(TcpConnectionState newState) {
    _state = newState;
    _stateController.add(newState);
  }
  
  /// Connect to the target server
  Future<bool> connect(String ip, int port) async {
    // Cancel any pending reconnection
    _reconnectTimer?.cancel();
    
    if (_state == TcpConnectionState.connected) {
      return true;
    }
    
    // Validate inputs
    if (ip.isEmpty || port <= 0 || port > 65535) {
      _lastError = 'Invalid IP or port: $ip:$port';
      _setState(TcpConnectionState.error);
      return false;
    }
    
    _targetIp = ip;
    _targetPort = port;
    _setState(TcpConnectionState.connecting);
    
    print('TcpService: Connecting to $_targetIp:$_targetPort');
    
    try {
      _socket = await Socket.connect(
        _targetIp, 
        _targetPort,
        timeout: Duration(seconds: 5),
      );
      
      print('TcpService: Connected successfully to $_targetIp:$_targetPort');
      
      _socket!.handleError((error) {
        print('TcpService: Socket error: $error');
        _lastError = error.toString();
        _handleDisconnect();
      });
      
      _socket!.done.then((_) {
        print('TcpService: Socket closed');
        _handleDisconnect();
      }).catchError((error) {
        print('TcpService: Socket done error: $error');
        _lastError = error.toString();
        _handleDisconnect();
      });
      
      _setState(TcpConnectionState.connected);
      _lastError = '';
      return true;
    } on SocketException catch (e) {
      print('TcpService: SocketException connecting to $_targetIp:$_targetPort - $e');
      _lastError = 'Cannot connect to $_targetIp:$_targetPort\n\nMake sure:\n1. Python receiver is running\n2. Run: adb reverse tcp:$_targetPort tcp:$_targetPort';
      _setState(TcpConnectionState.error);
      return false;
    } catch (e) {
      print('TcpService: Error connecting to $_targetIp:$_targetPort - $e');
      _lastError = 'Connection failed: $e';
      _setState(TcpConnectionState.error);
      return false;
    }
  }
  
  void _handleDisconnect() {
    if (_state == TcpConnectionState.disconnected) return;
    
    _socket = null;
    _setState(TcpConnectionState.disconnected);
  }
  
  /// Send sensor data
  bool send(SensorData data) {
    if (_socket == null || _state != TcpConnectionState.connected) {
      print('TcpService: Cannot send - not connected (socket: ${_socket != null}, state: $_state)');
      return false;
    }
    
    try {
      final jsonStr = data.toJsonString();
      print('TcpService: Sending ${data.type.name} data (${jsonStr.length} bytes)');
      _socket!.write(jsonStr);
      return true;
    } catch (e) {
      print('TcpService: Error sending data: $e');
      _lastError = e.toString();
      _handleDisconnect();
      return false;
    }
  }
  
  /// Send raw string
  bool sendRaw(String message) {
    if (_socket == null || _state != TcpConnectionState.connected) {
      return false;
    }
    
    try {
      _socket!.write(message);
      return true;
    } catch (e) {
      _lastError = e.toString();
      _handleDisconnect();
      return false;
    }
  }
  
  /// Disconnect from server
  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    
    try {
      await _socket?.close();
    } catch (_) {}
    
    _socket = null;
    _setState(TcpConnectionState.disconnected);
  }
  
  /// Dispose resources
  void dispose() {
    _reconnectTimer?.cancel();
    _socket?.destroy();
    _stateController.close();
  }
}
