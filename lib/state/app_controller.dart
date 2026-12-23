import 'package:flutter/foundation.dart';

import '../models/connected_device.dart';
import '../models/diagnostics_models.dart';
import '../models/router_config.dart';
import '../models/wifi_profile.dart';
import '../services/network_scanner.dart';
import '../services/ping_service.dart';
import '../services/router_client.dart';
import '../services/storage_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    StorageService? storage,
    NetworkScanner? scanner,
    PingService? pingService,
    RouterClient? routerClient,
  })  : _storage = storage ?? StorageService(),
        _scanner = scanner ?? NetworkScanner(),
        _pingService = pingService ?? PingService(),
        _routerClient = routerClient ?? RouterClient();

  final StorageService _storage;
  final NetworkScanner _scanner;
  final PingService _pingService;
  final RouterClient _routerClient;

  bool initialized = false;
  int currentTab = 0;

  RouterConfig config = const RouterConfig();
  List<WifiProfile> wifiProfiles = WifiProfile.defaults();
  Map<String, DeviceOverride> _overrides = {};
  List<ConnectedDevice> devices = [];

  RouterProbeResult? lastProbe;
  LocalInterfaceInfo? localInterface;

  bool isProbing = false;
  bool isScanning = false;
  bool isSyncingUbus = false;
  double scanProgress = 0;
  bool isShowingDemoDevices = false;

  bool isPinging = false;
  String pingTarget = '192.168.0.1';
  List<PingSample> pingSamples = [];
  String? ubusStatusMessage;
  String? wanIp;
  int? uptimeSeconds;

  bool get isUbusAuthenticated => _routerClient.isUbusAuthenticated;
  int get onlineCount => devices.where((d) => d.online && !d.blocked).length;
  int get blockedCount => devices.where((d) => d.blocked).length;
  int get priorityCount => devices.where((d) => d.priority).length;
  bool get isGatewayReachable => lastProbe?.reachable == true;

  String? get formattedUptime {
    final secs = uptimeSeconds;
    if (secs == null || secs <= 0) return null;
    final days = secs ~/ 86400;
    final hours = (secs % 86400) ~/ 3600;
    final minutes = (secs % 3600) ~/ 60;
    if (days > 0) return '${days}d ${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  PingSummary get pingSummary => PingSummary(
        host: pingTarget,
        samples: pingSamples,
      );

  Future<void> init() async {
    config = await _storage.loadConfig();
    wifiProfiles = await _storage.loadWifiProfiles();
    _overrides = await _storage.loadDeviceOverrides();
    pingTarget = config.host;
    localInterface = await _scanner.getLocalIpv4();

    if (config.demoModeFallback) {
      devices = _applyOverrides(_routerClient.demoDevices(config.subnetPrefix));
      isShowingDemoDevices = true;
    }

    initialized = true;
    notifyListeners();

    // Executa sondagem inicial sem travar a abertura da interface
    await probeRouter();
  }

  void setTab(int index) {
    if (currentTab == index) return;
    currentTab = index;
    notifyListeners();
  }

  void openWebPanel() {
    currentTab = 4;
    notifyListeners();
  }

  Future<void> updateConfig(RouterConfig next) async {
    final hostChanged = next.host != config.host;
    config = next;
    await _storage.saveConfig(config);
    if (hostChanged) {
      pingTarget = config.host;
      pingSamples = [];
      _routerClient.clearUbusSession();
      wanIp = null;
      uptimeSeconds = null;
    }
    notifyListeners();
    await probeRouter();
  }

  Future<void> probeRouter() async {
    isProbing = true;
    notifyListeners();

    localInterface = await _scanner.getLocalIpv4();
    lastProbe = await _routerClient.probeGateway(config);

    if (!lastProbe!.reachable && config.demoModeFallback && devices.isEmpty) {
      devices = _applyOverrides(_routerClient.demoDevices(config.subnetPrefix));
      isShowingDemoDevices = true;
    }

    isProbing = false;
    notifyListeners();
  }

  Future<void> scanLocalNetwork() async {
    if (isScanning) return;
    isScanning = true;
    scanProgress = 0;
    notifyListeners();

    localInterface = await _scanner.getLocalIpv4();
    final found = await _scanner.scanSubnet(
      subnetPrefix: config.subnetPrefix,
      gatewayIp: config.host,
      localIp: localInterface?.ip,
      onProgress: (p) {
        scanProgress = p;
        notifyListeners();
      },
    );

    List<ConnectedDevice> apiDevices = [];
    if (_routerClient.isUbusAuthenticated) {
      final snap = await _routerClient.fetchUbusSnapshot(config);
      apiDevices = snap.devices;
      if (snap.wanIp != null) wanIp = snap.wanIp;
      if (snap.uptimeSeconds != null) uptimeSeconds = snap.uptimeSeconds;
    }

    final merged = _mergeDevices(found, apiDevices);

    if (merged.isNotEmpty) {
      devices = _applyOverrides(merged);
      isShowingDemoDevices = false;
    } else if (config.demoModeFallback) {
      devices = _applyOverrides(_routerClient.demoDevices(config.subnetPrefix));
      isShowingDemoDevices = true;
    } else {
      devices = [];
      isShowingDemoDevices = false;
    }

    isScanning = false;
    scanProgress = 1;
    notifyListeners();
  }

  List<ConnectedDevice> _mergeDevices(
    List<ConnectedDevice> scanned,
    List<ConnectedDevice> apiDevices,
  ) {
    final byIp = <String, ConnectedDevice>{};
    for (final d in scanned) {
      byIp[d.ip] = d;
    }
    for (final d in apiDevices) {
      final existing = byIp[d.ip];
      if (existing == null) {
        byIp[d.ip] = d;
      } else {
        byIp[d.ip] = existing.copyWith(
          hostname: d.hostname.isNotEmpty && d.hostname != d.ip
              ? d.hostname
              : existing.hostname,
          mac: d.mac ?? existing.mac,
          source: DeviceSource.routerApi,
        );
      }
    }
    return byIp.values.toList();
  }

  Future<void> syncFromUbus() async {
    if (!_routerClient.isUbusAuthenticated || isSyncingUbus) return;
    isSyncingUbus = true;
    notifyListeners();

    final snap = await _routerClient.fetchUbusSnapshot(config);
    if (snap.wanIp != null) wanIp = snap.wanIp;
    if (snap.uptimeSeconds != null) uptimeSeconds = snap.uptimeSeconds;

    if (snap.devices.isNotEmpty) {
      final base = isShowingDemoDevices ? <ConnectedDevice>[] : devices;
      devices = _applyOverrides(_mergeDevices(base, snap.devices));
      isShowingDemoDevices = false;
    }

    if (snap.wifiProfiles.isNotEmpty) {
      final updated = List<WifiProfile>.from(wifiProfiles);
      for (final incoming in snap.wifiProfiles) {
        final idx = updated.indexWhere((p) => p.id == incoming.id);
        if (idx >= 0) {
          // Mantém a senha cadastrada localmente para o QR Code não ser apagado
          updated[idx] = updated[idx].copyWith(
            ssid: incoming.ssid,
            security: incoming.security,
            channel: incoming.channel,
            enabled: incoming.enabled,
          );
        } else {
          updated.add(incoming);
        }
      }
      wifiProfiles = updated;
      await _storage.saveWifiProfiles(wifiProfiles);
    }

    ubusStatusMessage = snap.notes.isEmpty
        ? 'Sessão ativa, mas este firmware restringiu os namespaces de leitura.'
        : 'Sincronizado via ubus: ${snap.notes.join(' • ')}.';

    isSyncingUbus = false;
    notifyListeners();
  }

  void logoutUbus() {
    _routerClient.clearUbusSession();
    ubusStatusMessage = 'Sessão ubus encerrada.';
    notifyListeners();
  }

  Future<void> saveDeviceOverride({
    required String deviceId,
    String? customName,
    required bool blocked,
    required bool priority,
    int? bandwidthLimitMbps,
  }) async {
    final cleanName = customName?.trim();
    final override = DeviceOverride(
      customName: (cleanName != null && cleanName.isNotEmpty) ? cleanName : null,
      blocked: blocked,
      priority: priority,
      bandwidthLimitMbps: bandwidthLimitMbps,
    );
    _overrides[deviceId] = override;
    await _storage.saveDeviceOverrides(_overrides);
    devices = _applyOverrides(devices);
    notifyListeners();
  }

  List<ConnectedDevice> _applyOverrides(List<ConnectedDevice> input) {
    return input.map((d) {
      final ov = _overrides[d.id];
      if (ov == null) return d;
      return d.copyWith(
        customName: ov.customName,
        clearCustomName: ov.customName == null,
        blocked: ov.blocked,
        priority: ov.priority,
        bandwidthLimitMbps: ov.bandwidthLimitMbps,
        clearBandwidthLimit: ov.bandwidthLimitMbps == null,
      );
    }).toList();
  }

  Future<void> updateWifiProfile(WifiProfile updated) async {
    wifiProfiles = wifiProfiles
        .map((p) => p.id == updated.id ? updated : p)
        .toList();
    await _storage.saveWifiProfiles(wifiProfiles);
    notifyListeners();
  }

  Future<void> runPingTest({required String host, int count = 6}) async {
    if (isPinging) return;
    pingTarget = host.trim().isEmpty ? config.host : host.trim();
    pingSamples = [];
    isPinging = true;
    notifyListeners();

    for (var seq = 1; seq <= count; seq++) {
      if (!isPinging) break;
      final sample = await _pingService.pingOnce(
        host: pingTarget,
        sequence: seq,
        fallbackPort: pingTarget == config.host ? config.port : 53,
      );
      pingSamples = [...pingSamples, sample];
      notifyListeners();
      if (seq < count) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }

    isPinging = false;
    notifyListeners();
  }

  void stopPingTest() {
    isPinging = false;
    notifyListeners();
  }

  Future<RouterActionResult> authenticateUbus({
    required String username,
    required String password,
  }) async {
    config = config.copyWith(username: username.trim());
    await _storage.saveConfig(config);
    final res = await _routerClient.tryUbusLogin(
      config: config,
      username: username.trim(),
      password: password,
    );
    ubusStatusMessage = res.message;
    notifyListeners();
    if (res.appliedOnRouter) {
      await syncFromUbus();
    }
    return res;
  }

  Future<RouterActionResult> rebootRouter() async {
    return _routerClient.rebootRouter(config);
  }

  Future<void> resetAllData() async {
    await _storage.clearAll();
    _routerClient.clearUbusSession();
    config = const RouterConfig();
    wifiProfiles = WifiProfile.defaults();
    _overrides = {};
    devices = _routerClient.demoDevices(config.subnetPrefix);
    isShowingDemoDevices = true;
    pingSamples = [];
    ubusStatusMessage = null;
    wanIp = null;
    uptimeSeconds = null;
    notifyListeners();
    await probeRouter();
  }
}
