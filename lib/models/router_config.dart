enum RouterAdapterMode {
  auto,
  webViewOnly,
  openWrtUbus,
}

extension RouterAdapterModeLabel on RouterAdapterMode {
  String get label {
    switch (this) {
      case RouterAdapterMode.auto:
        return 'Automático (Detectar)';
      case RouterAdapterMode.webViewOnly:
        return 'Somente Painel Web';
      case RouterAdapterMode.openWrtUbus:
        return 'OpenWrt / ubus (JSON-RPC)';
    }
  }

  String get key {
    switch (this) {
      case RouterAdapterMode.auto:
        return 'auto';
      case RouterAdapterMode.webViewOnly:
        return 'webview';
      case RouterAdapterMode.openWrtUbus:
        return 'ubus';
    }
  }

  static RouterAdapterMode fromKey(String? raw) {
    switch (raw) {
      case 'webview':
        return RouterAdapterMode.webViewOnly;
      case 'ubus':
        return RouterAdapterMode.openWrtUbus;
      default:
        return RouterAdapterMode.auto;
    }
  }
}

class RouterConfig {
  const RouterConfig({
    this.host = '192.168.0.1',
    this.port = 80,
    this.useHttps = false,
    this.adapterMode = RouterAdapterMode.auto,
    this.demoModeFallback = true,
    this.modelName = 'Technicolor MGA5331CLB',
    this.username = 'admin',
  });

  final String host;
  final int port;
  final bool useHttps;
  final RouterAdapterMode adapterMode;
  final bool demoModeFallback;
  final String modelName;
  final String username;

  String get scheme => useHttps ? 'https' : 'http';

  String get baseUrl {
    final isDefaultPort = (useHttps && port == 443) || (!useHttps && port == 80);
    return isDefaultPort ? '$scheme://$host' : '$scheme://$host:$port';
  }

  String get subnetPrefix {
    final parts = host.split('.');
    if (parts.length == 4) {
      return '${parts[0]}.${parts[1]}.${parts[2]}';
    }
    return '192.168.0';
  }

  RouterConfig copyWith({
    String? host,
    int? port,
    bool? useHttps,
    RouterAdapterMode? adapterMode,
    bool? demoModeFallback,
    String? modelName,
    String? username,
  }) {
    return RouterConfig(
      host: host ?? this.host,
      port: port ?? this.port,
      useHttps: useHttps ?? this.useHttps,
      adapterMode: adapterMode ?? this.adapterMode,
      demoModeFallback: demoModeFallback ?? this.demoModeFallback,
      modelName: modelName ?? this.modelName,
      username: username ?? this.username,
    );
  }

  Map<String, dynamic> toJson() => {
        'host': host,
        'port': port,
        'useHttps': useHttps,
        'adapterMode': adapterMode.key,
        'demoModeFallback': demoModeFallback,
        'modelName': modelName,
        'username': username,
      };

  factory RouterConfig.fromJson(Map<String, dynamic> json) {
    return RouterConfig(
      host: (json['host'] as String?)?.trim().isNotEmpty == true
          ? (json['host'] as String).trim()
          : '192.168.0.1',
      port: (json['port'] as int?) ?? 80,
      useHttps: (json['useHttps'] as bool?) ?? false,
      adapterMode: RouterAdapterModeLabel.fromKey(json['adapterMode'] as String?),
      demoModeFallback: (json['demoModeFallback'] as bool?) ?? true,
      modelName: (json['modelName'] as String?) ?? 'Technicolor MGA5331CLB',
      username: (json['username'] as String?) ?? 'admin',
    );
  }
}
