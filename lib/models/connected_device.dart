enum DeviceKind {
  phone,
  laptop,
  tv,
  iot,
  console,
  router,
  unknown,
}

enum DeviceConnection {
  wifi5,
  wifi24,
  ethernet,
  guest,
  unknown,
}

enum DeviceSource {
  liveScan,
  routerApi,
  demo,
}

class ConnectedDevice {
  const ConnectedDevice({
    required this.id,
    required this.ip,
    required this.hostname,
    this.customName,
    this.mac,
    this.vendor,
    this.kind = DeviceKind.unknown,
    this.connection = DeviceConnection.unknown,
    this.online = true,
    this.blocked = false,
    this.priority = false,
    this.bandwidthLimitMbps,
    this.latencyMs,
    this.rxMbps,
    this.txMbps,
    this.openPorts = const [],
    this.source = DeviceSource.demo,
  });

  final String id;
  final String ip;
  final String hostname;
  final String? customName;
  final String? mac;
  final String? vendor;
  final DeviceKind kind;
  final DeviceConnection connection;
  final bool online;
  final bool blocked;
  final bool priority;
  final int? bandwidthLimitMbps;
  final int? latencyMs;
  final double? rxMbps;
  final double? txMbps;
  final List<int> openPorts;
  final DeviceSource source;

  String get displayName =>
      (customName != null && customName!.trim().isNotEmpty)
          ? customName!.trim()
          : (hostname.isNotEmpty ? hostname : ip);

  String get connectionLabel {
    switch (connection) {
      case DeviceConnection.wifi5:
        return 'Wi-Fi 5 GHz';
      case DeviceConnection.wifi24:
        return 'Wi-Fi 2.4 GHz';
      case DeviceConnection.ethernet:
        return 'Cabo LAN';
      case DeviceConnection.guest:
        return 'Visitantes';
      case DeviceConnection.unknown:
        return 'Rede Local';
    }
  }

  ConnectedDevice copyWith({
    String? ip,
    String? hostname,
    String? customName,
    bool clearCustomName = false,
    String? mac,
    String? vendor,
    DeviceKind? kind,
    DeviceConnection? connection,
    bool? online,
    bool? blocked,
    bool? priority,
    int? bandwidthLimitMbps,
    bool clearBandwidthLimit = false,
    int? latencyMs,
    double? rxMbps,
    double? txMbps,
    List<int>? openPorts,
    DeviceSource? source,
  }) {
    return ConnectedDevice(
      id: id,
      ip: ip ?? this.ip,
      hostname: hostname ?? this.hostname,
      customName: clearCustomName ? null : (customName ?? this.customName),
      mac: mac ?? this.mac,
      vendor: vendor ?? this.vendor,
      kind: kind ?? this.kind,
      connection: connection ?? this.connection,
      online: online ?? this.online,
      blocked: blocked ?? this.blocked,
      priority: priority ?? this.priority,
      bandwidthLimitMbps: clearBandwidthLimit
          ? null
          : (bandwidthLimitMbps ?? this.bandwidthLimitMbps),
      latencyMs: latencyMs ?? this.latencyMs,
      rxMbps: rxMbps ?? this.rxMbps,
      txMbps: txMbps ?? this.txMbps,
      openPorts: openPorts ?? this.openPorts,
      source: source ?? this.source,
    );
  }
}

class DeviceOverride {
  const DeviceOverride({
    this.customName,
    this.blocked = false,
    this.priority = false,
    this.bandwidthLimitMbps,
  });

  final String? customName;
  final bool blocked;
  final bool priority;
  final int? bandwidthLimitMbps;

  Map<String, dynamic> toJson() => {
        'customName': customName,
        'blocked': blocked,
        'priority': priority,
        'bandwidthLimitMbps': bandwidthLimitMbps,
      };

  factory DeviceOverride.fromJson(Map<String, dynamic> json) {
    return DeviceOverride(
      customName: json['customName'] as String?,
      blocked: (json['blocked'] as bool?) ?? false,
      priority: (json['priority'] as bool?) ?? false,
      bandwidthLimitMbps: json['bandwidthLimitMbps'] as int?,
    );
  }
}
