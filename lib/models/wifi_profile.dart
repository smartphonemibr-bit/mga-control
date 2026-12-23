class WifiProfile {
  const WifiProfile({
    required this.id,
    required this.label,
    required this.band,
    required this.ssid,
    required this.password,
    this.security = 'WPA3/WPA2',
    this.channel = 'Auto',
    this.enabled = true,
    this.hidden = false,
    this.isGuest = false,
    this.bandwidthLimitMbps,
  });

  final String id;
  final String label;
  final String band;
  final String ssid;
  final String password;
  final String security;
  final String channel;
  final bool enabled;
  final bool hidden;
  final bool isGuest;
  final int? bandwidthLimitMbps;

  String get qrPayload {
    String escape(String value) {
      return value
          .replaceAll(r'\', r'\\')
          .replaceAll(';', r'\;')
          .replaceAll(',', r'\,')
          .replaceAll(':', r'\:');
    }

    final type = security.toUpperCase().contains('OPEN') || password.isEmpty
        ? 'nopass'
        : 'WPA';
    final hiddenFlag = hidden ? 'true' : 'false';
    return 'WIFI:T:$type;S:${escape(ssid)};P:${escape(password)};H:$hiddenFlag;;';
  }

  WifiProfile copyWith({
    String? ssid,
    String? password,
    String? security,
    String? channel,
    bool? enabled,
    bool? hidden,
    int? bandwidthLimitMbps,
    bool clearBandwidthLimit = false,
  }) {
    return WifiProfile(
      id: id,
      label: label,
      band: band,
      ssid: ssid ?? this.ssid,
      password: password ?? this.password,
      security: security ?? this.security,
      channel: channel ?? this.channel,
      enabled: enabled ?? this.enabled,
      hidden: hidden ?? this.hidden,
      isGuest: isGuest,
      bandwidthLimitMbps: clearBandwidthLimit
          ? null
          : (bandwidthLimitMbps ?? this.bandwidthLimitMbps),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'band': band,
        'ssid': ssid,
        'password': password,
        'security': security,
        'channel': channel,
        'enabled': enabled,
        'hidden': hidden,
        'isGuest': isGuest,
        'bandwidthLimitMbps': bandwidthLimitMbps,
      };

  factory WifiProfile.fromJson(Map<String, dynamic> json) {
    return WifiProfile(
      id: json['id'] as String,
      label: json['label'] as String,
      band: json['band'] as String,
      ssid: json['ssid'] as String,
      password: (json['password'] as String?) ?? '',
      security: (json['security'] as String?) ?? 'WPA2-PSK',
      channel: (json['channel'] as String?) ?? 'Auto',
      enabled: (json['enabled'] as bool?) ?? true,
      hidden: (json['hidden'] as bool?) ?? false,
      isGuest: (json['isGuest'] as bool?) ?? false,
      bandwidthLimitMbps: json['bandwidthLimitMbps'] as int?,
    );
  }

  static List<WifiProfile> defaults() => const [
        WifiProfile(
          id: 'wifi_5g',
          label: 'Rede Principal 5 GHz',
          band: '5 GHz • Wi-Fi 6',
          ssid: 'MGA5331_5G',
          password: '',
          security: 'WPA3/WPA2',
          channel: 'Auto (36-165)',
        ),
        WifiProfile(
          id: 'wifi_24g',
          label: 'Rede Principal 2.4 GHz',
          band: '2.4 GHz • Wi-Fi 6',
          ssid: 'MGA5331_2.4G',
          password: '',
          security: 'WPA2-PSK',
          channel: 'Auto (1-11)',
        ),
        WifiProfile(
          id: 'wifi_guest',
          label: 'Rede de Visitantes',
          band: '2.4 / 5 GHz • Isolada',
          ssid: 'MGA5331_Visitantes',
          password: '',
          security: 'WPA2-PSK',
          channel: 'Auto',
          enabled: false,
          isGuest: true,
          bandwidthLimitMbps: 30,
        ),
      ];
}
