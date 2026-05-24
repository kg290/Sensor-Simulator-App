import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_config.dart';

/// Service for persisting configuration
class ConfigService {
  static const String _configKey = 'app_config';
  
  /// Load configuration from storage
  Future<AppConfig> loadConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_configKey);
      
      if (jsonString != null) {
        final json = jsonDecode(jsonString) as Map<String, dynamic>;
        return AppConfig.fromJson(json);
      }
    } catch (e) {
      // Return default config on error
    }
    
    return AppConfig();
  }
  
  /// Save configuration to storage
  Future<bool> saveConfig(AppConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = jsonEncode(config.toJson());
      return prefs.setString(_configKey, jsonString);
    } catch (e) {
      return false;
    }
  }
}
