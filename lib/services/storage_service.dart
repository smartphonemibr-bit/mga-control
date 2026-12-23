import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/connected_device.dart';
import '../models/router_config.dart';
import '../models/wifi_profile.dart';

class StorageService {
  static const _configKey = 'mga_router_config_v1';
  static const _wifiProfilesKey = 'mga_wifi_profiles_v1';
  static const _deviceOverridesKey = 'mga_device_overrides_v1';

  Future<RouterConfig> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_configKey);
    if (raw == null || raw.isEmpty) {
      return const RouterConfig();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return RouterConfig.fromJson(map);
    } catch (_) {
      return const RouterConfig();
    }
  }

  Future<void> saveConfig(RouterConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_configKey, jsonEncode(config.toJson()));
  }

  Future<List<WifiProfile>> loadWifiProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_wifiProfilesKey);
    if (raw == null || raw.isEmpty) {
      return WifiProfile.defaults();
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final profiles = list
          .map((item) => WifiProfile.fromJson(item as Map<String, dynamic>))
          .toList();
      return profiles.isEmpty ? WifiProfile.defaults() : profiles;
    } catch (_) {
      return WifiProfile.defaults();
    }
  }

  Future<void> saveWifiProfiles(List<WifiProfile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = profiles.map((p) => p.toJson()).toList();
    await prefs.setString(_wifiProfilesKey, jsonEncode(payload));
  }

  Future<Map<String, DeviceOverride>> loadDeviceOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deviceOverridesKey);
    if (raw == null || raw.isEmpty) {
      return {};
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (key, value) => MapEntry(
          key,
          DeviceOverride.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveDeviceOverrides(
    Map<String, DeviceOverride> overrides,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = overrides.map((key, value) => MapEntry(key, value.toJson()));
    await prefs.setString(_deviceOverridesKey, jsonEncode(payload));
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_configKey);
    await prefs.remove(_wifiProfilesKey);
    await prefs.remove(_deviceOverridesKey);
  }
}
