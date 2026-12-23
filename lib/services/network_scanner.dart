import 'dart:async';
import 'dart:io';

import '../models/connected_device.dart';

class LocalInterfaceInfo {
  const LocalInterfaceInfo({
    required this.name,
    required this.ip,
  });

  final String name;
  final String ip;
}

class NetworkScanner {
  static const List<int> _commonPorts = [80, 443, 53, 8080, 554, 62078, 5353, 8008];

  Future<LocalInterfaceInfo?> getLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      // Prefere interfaces Wi-Fi/Ethernet privadas
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (_isPrivateIpv4(ip)) {
            return LocalInterfaceInfo(name: iface.name, ip: ip);
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  bool _isPrivateIpv4(String ip) {
    return ip.startsWith('192.168.') ||
        ip.startsWith('10.') ||
        RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(ip);
  }

  Future<List<ConnectedDevice>> scanSubnet({
    required String subnetPrefix,
    required String gatewayIp,
    String? localIp,
    void Function(double progress)? onProgress,
  }) async {
    final discovered = <ConnectedDevice>[];
    final targets = List<String>.generate(254, (i) => '$subnetPrefix.${i + 1}');
    const batchSize = 24;

    for (var start = 0; start < targets.length; start += batchSize) {
      final end = (start + batchSize).clamp(0, targets.length);
      final batch = targets.sublist(start, end);

      final results = await Future.wait(
        batch.map(
          (ip) => _probeHost(
            ip: ip,
            isGateway: ip == gatewayIp,
            isSelf: ip == localIp,
          ),
        ),
      );

      for (final device in results) {
        if (device != null) {
          discovered.add(device);
        }
      }

      onProgress?.call(end / targets.length);
    }

    discovered.sort((a, b) {
      if (a.ip == gatewayIp) return -1;
      if (b.ip == gatewayIp) return 1;
      return _ipToInt(a.ip).compareTo(_ipToInt(b.ip));
    });

    return discovered;
  }

  Future<ConnectedDevice?> _probeHost({
    required String ip,
    required bool isGateway,
    required bool isSelf,
  }) async {
    final openPorts = <int>[];
    int? bestLatency;

    if (isSelf) {
      return ConnectedDevice(
        id: ip,
        ip: ip,
        hostname: 'Este smartphone',
        kind: DeviceKind.phone,
        connection: DeviceConnection.unknown,
        online: true,
        latencyMs: 1,
        source: DeviceSource.liveScan,
      );
    }

    final portsToTry = isGateway ? const [80, 443, 53] : _commonPorts;
    for (final port in portsToTry) {
      final sw = Stopwatch()..start();
      try {
        final socket = await Socket.connect(
          ip,
          port,
          timeout: Duration(milliseconds: isGateway ? 450 : 180),
        );
        sw.stop();
        socket.destroy();
        openPorts.add(port);
        final elapsed = sw.elapsedMilliseconds;
        if (bestLatency == null || elapsed < bestLatency) {
          bestLatency = elapsed;
        }
        // Para hosts comuns, parar após encontrar 2 portas abertas acelera bastante
        if (!isGateway && openPorts.length >= 2) break;
      } catch (_) {
        // Sem resposta nessa porta
      }
    }

    if (openPorts.isEmpty && !isGateway) {
      return null;
    }

    if (openPorts.isEmpty && isGateway) {
      return null;
    }

    String hostname = isGateway ? 'Roteador MGA5331CLB' : ip;
    try {
      final addr = InternetAddress(ip);
      final resolved = await addr.reverse().timeout(
            const Duration(milliseconds: 350),
          );
      if (resolved.host.isNotEmpty && resolved.host != ip) {
        hostname = resolved.host;
      }
    } catch (_) {
      // Reverse DNS nem sempre está disponível em redes domésticas
    }

    return ConnectedDevice(
      id: ip,
      ip: ip,
      hostname: hostname,
      kind: _inferKind(isGateway: isGateway, openPorts: openPorts, hostname: hostname),
      connection: isGateway ? DeviceConnection.ethernet : DeviceConnection.unknown,
      online: true,
      latencyMs: bestLatency,
      openPorts: openPorts,
      source: DeviceSource.liveScan,
    );
  }

  DeviceKind _inferKind({
    required bool isGateway,
    required List<int> openPorts,
    required String hostname,
  }) {
    if (isGateway) return DeviceKind.router;
    final lower = hostname.toLowerCase();
    if (lower.contains('tv') || lower.contains('samsung') || lower.contains('lg') || openPorts.contains(8008)) {
      return DeviceKind.tv;
    }
    if (lower.contains('iphone') || lower.contains('android') || lower.contains('pixel') || openPorts.contains(62078)) {
      return DeviceKind.phone;
    }
    if (lower.contains('mac') || lower.contains('laptop') || lower.contains('notebook') || lower.contains('desktop')) {
      return DeviceKind.laptop;
    }
    if (lower.contains('ps5') || lower.contains('xbox') || lower.contains('nintendo')) {
      return DeviceKind.console;
    }
    if (openPorts.contains(554)) {
      return DeviceKind.iot;
    }
    return DeviceKind.unknown;
  }

  int _ipToInt(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return 0;
    return (int.tryParse(parts[0]) ?? 0) << 24 |
        (int.tryParse(parts[1]) ?? 0) << 16 |
        (int.tryParse(parts[2]) ?? 0) << 8 |
        (int.tryParse(parts[3]) ?? 0);
  }
}
