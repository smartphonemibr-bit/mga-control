import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models/connected_device.dart';
import '../models/diagnostics_models.dart';
import '../models/router_config.dart';
import '../models/wifi_profile.dart';

class RouterActionResult {
  const RouterActionResult({
    required this.appliedOnRouter,
    required this.message,
  });

  final bool appliedOnRouter;
  final String message;
}

class UbusSnapshot {
  const UbusSnapshot({
    this.devices = const [],
    this.wifiProfiles = const [],
    this.wanIp,
    this.uptimeSeconds,
    this.notes = const [],
  });

  final List<ConnectedDevice> devices;
  final List<WifiProfile> wifiProfiles;
  final String? wanIp;
  final int? uptimeSeconds;
  final List<String> notes;
}

class RouterClient {
  static final RegExp _titleRegex = RegExp(
    r'<title[^>]*>(.*?)</title>',
    caseSensitive: false,
    dotAll: true,
  );

  static const List<String> _knownFingerprintPaths = [
    '/cgi-bin/luci',
    '/modals/gateway-modal.lp',
    '/login.lp',
    '/js/srp-min.js',
    '/authenticate',
    '/api/v1/system/info',
    '/api/status',
  ];

  String? _ubusSessionId;

  bool get isUbusAuthenticated =>
      _ubusSessionId != null && _ubusSessionId!.isNotEmpty;

  void clearUbusSession() {
    _ubusSessionId = null;
  }

  http.Client _createScopedClient(RouterConfig config) {
    final ioClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    // Permite certificado autoassinado APENAS para o IP local configurado pelo usuário.
    if (config.useHttps) {
      ioClient.badCertificateCallback = (cert, host, port) => host == config.host;
    }
    return IOClient(ioClient);
  }

  Future<RouterProbeResult> probeGateway(RouterConfig config) async {
    final targetUrl = config.baseUrl;
    final checkedAt = DateTime.now();
    final client = _createScopedClient(config);

    try {
      final sw = Stopwatch()..start();
      final response = await client
          .get(
            Uri.parse(targetUrl),
            headers: const {'Accept': 'text/html,application/json,*/*'},
          )
          .timeout(const Duration(seconds: 4));
      sw.stop();

      final body = response.body;
      final lowerBody = body.toLowerCase();
      final titleMatch = _titleRegex.firstMatch(body);
      final title = titleMatch?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim();

      final headers = <String, String>{};
      response.headers.forEach((k, v) {
        headers[k] = v;
      });

      final serverHeader = headers['server'];
      final wwwAuth = headers['www-authenticate']?.toLowerCase() ?? '';

      String authHint = 'Formulário Web / Cookie';
      if (wwwAuth.contains('digest')) {
        authHint = 'HTTP Digest';
      } else if (wwwAuth.contains('basic')) {
        authHint = 'HTTP Basic';
      } else if (lowerBody.contains('srp') || lowerBody.contains('authenticate')) {
        authHint = 'SRP / Sessão (Technicolor)';
      }

      final detectedEndpoints = await _probeKnownEndpoints(client, config);
      final ubusAvailable = await _checkUbus(client, config);
      if (ubusAvailable && !detectedEndpoints.contains('/ubus (JSON-RPC)')) {
        detectedEndpoints.insert(0, '/ubus (JSON-RPC)');
      }

      String? detectedPlatform;
      if (ubusAvailable ||
          detectedEndpoints.any((p) => p.startsWith('/cgi-bin/luci')) ||
          lowerBody.contains('luci') ||
          lowerBody.contains('openwrt')) {
        detectedPlatform = 'OpenWrt / LuCI';
      } else if (detectedEndpoints.any((p) => p.contains('.lp') || p.contains('srp')) ||
          lowerBody.contains('technicolor') ||
          lowerBody.contains('vantiva')) {
        detectedPlatform = 'Technicolor / Vantiva WebUI';
      } else if (serverHeader != null && serverHeader.toLowerCase().contains('nginx')) {
        detectedPlatform = 'Homeware (nginx)';
      } else if (serverHeader != null && serverHeader.isNotEmpty) {
        detectedPlatform = serverHeader;
      }

      return RouterProbeResult(
        reachable: true,
        checkedAt: checkedAt,
        targetUrl: targetUrl,
        statusCode: response.statusCode,
        latencyMs: sw.elapsedMilliseconds,
        serverHeader: serverHeader,
        pageTitle: (title != null && title.isNotEmpty) ? title : null,
        authHint: authHint,
        detectedPlatform: detectedPlatform ?? 'Gateway HTTP',
        ubusAvailable: ubusAvailable,
        detectedEndpoints: detectedEndpoints,
        headers: headers,
      );
    } on TimeoutException {
      return RouterProbeResult(
        reachable: false,
        checkedAt: checkedAt,
        targetUrl: targetUrl,
        errorMessage:
            'Tempo esgotado ao acessar $targetUrl. Confira se o celular está no Wi-Fi do roteador.',
      );
    } catch (e) {
      return RouterProbeResult(
        reachable: false,
        checkedAt: checkedAt,
        targetUrl: targetUrl,
        errorMessage: 'Não foi possível conectar em $targetUrl: $e',
      );
    } finally {
      client.close();
    }
  }

  /// Faz sondagem somente-leitura (GET) em rotas conhecidas de firmwares OpenWrt/Technicolor
  /// para ajudar a identificar a interface sem enviar credenciais.
  Future<List<String>> _probeKnownEndpoints(
    http.Client client,
    RouterConfig config,
  ) async {
    final results = await Future.wait(
      _knownFingerprintPaths.map((path) async {
        try {
          final res = await client
              .get(Uri.parse('${config.baseUrl}$path'))
              .timeout(const Duration(milliseconds: 1400));
          // Considera responsivos códigos que indicam existência real da rota
          if (res.statusCode == 200 ||
              res.statusCode == 401 ||
              res.statusCode == 403 ||
              res.statusCode == 302) {
            return '$path (${res.statusCode})';
          }
          return null;
        } catch (_) {
          return null;
        }
      }),
    );

    return results.whereType<String>().toList();
  }

  Future<bool> _checkUbus(http.Client client, RouterConfig config) async {
    try {
      final res = await client
          .post(
            Uri.parse('${config.baseUrl}/ubus'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': 1,
              'method': 'call',
              'params': [
                '00000000000000000000000000000000',
                'session',
                'access',
                {},
              ],
            }),
          )
          .timeout(const Duration(seconds: 2));
      return res.statusCode == 200 && res.body.contains('jsonrpc');
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> _ubusCall(
    http.Client client,
    RouterConfig config,
    String object,
    String method, [
    Map<String, dynamic> args = const {},
  ]) async {
    final token = _ubusSessionId;
    if (token == null || token.isEmpty) return null;

    try {
      final res = await client
          .post(
            Uri.parse('${config.baseUrl}/ubus'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': 42,
              'method': 'call',
              'params': [token, object, method, args],
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final result = decoded['result'];
      if (result is List && result.length >= 2 && result[0] == 0) {
        final data = result[1];
        if (data is Map<String, dynamic>) return data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<RouterActionResult> tryUbusLogin({
    required RouterConfig config,
    required String username,
    required String password,
  }) async {
    final client = _createScopedClient(config);
    try {
      final res = await client
          .post(
            Uri.parse('${config.baseUrl}/ubus'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': 10,
              'method': 'call',
              'params': [
                '00000000000000000000000000000000',
                'session',
                'login',
                {
                  'username': username,
                  'password': password,
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode != 200) {
        return RouterActionResult(
          appliedOnRouter: false,
          message: 'HTTP ${res.statusCode} ao tentar login ubus.',
        );
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final result = decoded['result'];
      if (result is List && result.length >= 2 && result[0] == 0) {
        final sessionData = result[1] as Map<String, dynamic>?;
        final token = sessionData?['ubus_rpc_session'] as String?;
        if (token != null && token.isNotEmpty) {
          _ubusSessionId = token;
          return const RouterActionResult(
            appliedOnRouter: true,
            message: 'Sessão OpenWrt / ubus autenticada com sucesso.',
          );
        }
      }
      return const RouterActionResult(
        appliedOnRouter: false,
        message: 'Credenciais recusadas ou firmware não permite login via ubus.',
      );
    } catch (e) {
      return RouterActionResult(
        appliedOnRouter: false,
        message: 'Falha ao comunicar com /ubus: $e',
      );
    } finally {
      client.close();
    }
  }

  /// Coleta informações reais via ubus (uptime, WAN IP, dispositivos DHCP/hosts e SSIDs Wi-Fi)
  /// quando a sessão OpenWrt/ubus está autenticada e o firmware autoriza esses namespaces.
  Future<UbusSnapshot> fetchUbusSnapshot(RouterConfig config) async {
    if (!isUbusAuthenticated) return const UbusSnapshot();

    final client = _createScopedClient(config);
    final notes = <String>[];
    final devices = <ConnectedDevice>[];
    final wifiProfiles = <WifiProfile>[];
    String? wanIp;
    int? uptimeSeconds;

    try {
      // 1) Uptime do sistema
      final sysInfo = await _ubusCall(client, config, 'system', 'info');
      if (sysInfo != null) {
        final rawUptime = sysInfo['uptime'];
        if (rawUptime is num) {
          uptimeSeconds = rawUptime.toInt();
          notes.add('Uptime carregado');
        }
      }

      // 2) IP WAN
      for (final iface in const ['wan', 'wwan', 'lte', 'mobile']) {
        final wanData = await _ubusCall(
          client,
          config,
          'network.interface.$iface',
          'status',
        );
        final ipv4 = wanData?['ipv4-address'];
        if (ipv4 is List && ipv4.isNotEmpty && ipv4.first is Map<String, dynamic>) {
          final addr = (ipv4.first as Map<String, dynamic>)['address'] as String?;
          if (addr != null && addr.isNotEmpty) {
            wanIp = addr;
            notes.add('WAN ($iface) carregada');
            break;
          }
        }
      }

      // 3) Dispositivos via DHCP leases (luci-rpc)
      final leasesResp = await _ubusCall(client, config, 'luci-rpc', 'getDHCPLeases');
      final dhcpLeases = leasesResp?['dhcp_leases'];
      if (dhcpLeases is List) {
        for (final entry in dhcpLeases) {
          if (entry is! Map<String, dynamic>) continue;
          final ip = (entry['ipaddr'] as String?) ?? '';
          if (ip.isEmpty) continue;
          final mac = entry['macaddr'] as String?;
          final hostname = (entry['hostname'] as String?)?.trim();
          devices.add(
            ConnectedDevice(
              id: ip,
              ip: ip,
              hostname: (hostname != null && hostname.isNotEmpty) ? hostname : ip,
              mac: mac?.toUpperCase(),
              kind: _inferKindFromName(hostname ?? ''),
              connection: DeviceConnection.unknown,
              online: true,
              source: DeviceSource.routerApi,
            ),
          );
        }
        if (devices.isNotEmpty) {
          notes.add('${devices.length} leases DHCP carregados');
        }
      }

      // 4) Status Wi-Fi (network.wireless)
      final wireless = await _ubusCall(client, config, 'network.wireless', 'status');
      if (wireless != null) {
        wireless.forEach((radioKey, radioVal) {
          if (radioVal is! Map<String, dynamic>) return;
          final configMap = radioVal['config'] as Map<String, dynamic>?;
          final bandRaw = (configMap?['band'] as String?) ?? '';
          final is5g = bandRaw.contains('5') || radioKey.contains('1');
          final interfaces = radioVal['interfaces'];
          if (interfaces is! List) return;

          for (var i = 0; i < interfaces.length; i++) {
            final iface = interfaces[i];
            if (iface is! Map<String, dynamic>) continue;
            final ifCfg = iface['config'] as Map<String, dynamic>?;
            final ssid = (ifCfg?['ssid'] as String?)?.trim();
            if (ssid == null || ssid.isEmpty) continue;
            final encryption = (ifCfg?['encryption'] as String?) ?? 'WPA2-PSK';
            final disabled = (radioVal['disabled'] == true) || (ifCfg?['disabled'] == true);
            final isGuest = ssid.toLowerCase().contains('guest') ||
                ssid.toLowerCase().contains('visit');
            wifiProfiles.add(
              WifiProfile(
                id: isGuest ? 'wifi_guest' : (is5g ? 'wifi_5g' : 'wifi_24g'),
                label: isGuest
                    ? 'Rede de Visitantes'
                    : (is5g ? 'Rede Principal 5 GHz' : 'Rede Principal 2.4 GHz'),
                band: is5g ? '5 GHz • Wi-Fi 6' : '2.4 GHz • Wi-Fi 6',
                ssid: ssid,
                password: '',
                security: encryption.toUpperCase(),
                channel: (configMap?['channel']?.toString()) ?? 'Auto',
                enabled: !disabled,
                isGuest: isGuest,
              ),
            );
          }
        });
        if (wifiProfiles.isNotEmpty) {
          notes.add('${wifiProfiles.length} SSIDs Wi-Fi lidos');
        }
      }

      return UbusSnapshot(
        devices: devices,
        wifiProfiles: wifiProfiles,
        wanIp: wanIp,
        uptimeSeconds: uptimeSeconds,
        notes: notes,
      );
    } finally {
      client.close();
    }
  }

  DeviceKind _inferKindFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('iphone') || lower.contains('android') || lower.contains('galaxy') || lower.contains('pixel')) {
      return DeviceKind.phone;
    }
    if (lower.contains('tv') || lower.contains('lg') || lower.contains('samsung') || lower.contains('roku')) {
      return DeviceKind.tv;
    }
    if (lower.contains('mac') || lower.contains('notebook') || lower.contains('laptop') || lower.contains('pc')) {
      return DeviceKind.laptop;
    }
    if (lower.contains('ps5') || lower.contains('ps4') || lower.contains('xbox') || lower.contains('switch')) {
      return DeviceKind.console;
    }
    return DeviceKind.unknown;
  }

  Future<RouterActionResult> rebootRouter(RouterConfig config) async {
    final token = _ubusSessionId;
    if (token == null || token.isEmpty) {
      return const RouterActionResult(
        appliedOnRouter: false,
        message:
            'Sessão API não autenticada neste firmware. Use o Painel Web embutido para reiniciar com segurança.',
      );
    }

    final client = _createScopedClient(config);
    try {
      final res = await client
          .post(
            Uri.parse('${config.baseUrl}/ubus'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': 99,
              'method': 'call',
              'params': [token, 'system', 'reboot', {}],
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        return const RouterActionResult(
          appliedOnRouter: true,
          message: 'Comando de reinício enviado ao roteador via ubus.',
        );
      }
      return RouterActionResult(
        appliedOnRouter: false,
        message: 'Resposta HTTP ${res.statusCode}. Reinicie pelo Painel Web.',
      );
    } catch (e) {
      return RouterActionResult(
        appliedOnRouter: false,
        message: 'Não foi possível enviar o reinício via API: $e',
      );
    } finally {
      client.close();
    }
  }

  List<ConnectedDevice> demoDevices(String subnetPrefix) => [
        ConnectedDevice(
          id: '$subnetPrefix.1',
          ip: '$subnetPrefix.1',
          hostname: 'Technicolor MGA5331CLB',
          mac: 'XX:XX:XX:00:00:01',
          vendor: 'Vantiva / Technicolor',
          kind: DeviceKind.router,
          connection: DeviceConnection.ethernet,
          online: true,
          latencyMs: 1,
          rxMbps: 412.4,
          txMbps: 58.2,
          openPorts: const [53, 80, 443],
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.12',
          ip: '$subnetPrefix.12',
          hostname: 'Galaxy S24 (Demo)',
          mac: 'XX:XX:XX:AA:12:04',
          vendor: 'Samsung',
          kind: DeviceKind.phone,
          connection: DeviceConnection.wifi5,
          online: true,
          priority: true,
          latencyMs: 4,
          rxMbps: 84.5,
          txMbps: 19.3,
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.18',
          ip: '$subnetPrefix.18',
          hostname: 'Notebook Trabalho (Demo)',
          mac: 'XX:XX:XX:BB:18:22',
          vendor: 'Intel Wi-Fi 6',
          kind: DeviceKind.laptop,
          connection: DeviceConnection.wifi5,
          online: true,
          latencyMs: 3,
          rxMbps: 120.0,
          txMbps: 24.8,
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.25',
          ip: '$subnetPrefix.25',
          hostname: 'Smart TV Sala (Demo)',
          mac: 'XX:XX:XX:CC:25:90',
          vendor: 'LG Electronics',
          kind: DeviceKind.tv,
          connection: DeviceConnection.ethernet,
          online: true,
          bandwidthLimitMbps: 80,
          latencyMs: 2,
          rxMbps: 34.2,
          txMbps: 2.1,
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.33',
          ip: '$subnetPrefix.33',
          hostname: 'Console PS5 (Demo)',
          mac: 'XX:XX:XX:DD:33:11',
          vendor: 'Sony',
          kind: DeviceKind.console,
          connection: DeviceConnection.ethernet,
          online: true,
          priority: true,
          latencyMs: 2,
          rxMbps: 145.6,
          txMbps: 11.4,
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.41',
          ip: '$subnetPrefix.41',
          hostname: 'Lâmpada Inteligente (Demo)',
          mac: 'XX:XX:XX:EE:41:07',
          vendor: 'Espressif IoT',
          kind: DeviceKind.iot,
          connection: DeviceConnection.wifi24,
          online: true,
          latencyMs: 14,
          rxMbps: 0.2,
          txMbps: 0.1,
          source: DeviceSource.demo,
        ),
        ConnectedDevice(
          id: '$subnetPrefix.64',
          ip: '$subnetPrefix.64',
          hostname: 'Tablet Visita (Demo)',
          mac: 'XX:XX:XX:FF:64:89',
          vendor: 'Desconhecido',
          kind: DeviceKind.phone,
          connection: DeviceConnection.guest,
          online: true,
          blocked: true,
          bandwidthLimitMbps: 10,
          latencyMs: 9,
          rxMbps: 0.0,
          txMbps: 0.0,
          source: DeviceSource.demo,
        ),
      ];
}
