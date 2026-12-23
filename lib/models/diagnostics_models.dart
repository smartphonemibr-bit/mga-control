class RouterProbeResult {
  const RouterProbeResult({
    required this.reachable,
    required this.checkedAt,
    required this.targetUrl,
    this.statusCode,
    this.latencyMs,
    this.serverHeader,
    this.pageTitle,
    this.authHint,
    this.detectedPlatform,
    this.ubusAvailable = false,
    this.detectedEndpoints = const [],
    this.errorMessage,
    this.headers = const {},
  });

  final bool reachable;
  final DateTime checkedAt;
  final String targetUrl;
  final int? statusCode;
  final int? latencyMs;
  final String? serverHeader;
  final String? pageTitle;
  final String? authHint;
  final String? detectedPlatform;
  final bool ubusAvailable;
  final List<String> detectedEndpoints;
  final String? errorMessage;
  final Map<String, String> headers;

  /// Gera um relatório textual sanitizado (sem senhas, cookies ou tokens)
  /// pronto para compartilhar e diagnosticar o firmware do roteador.
  String toSanitizedReport({String modelName = 'Technicolor MGA5331CLB'}) {
    const redactedHeaders = {
      'set-cookie',
      'cookie',
      'authorization',
      'proxy-authorization',
      'x-csrf-token',
      'x-auth-token',
    };

    final buf = StringBuffer()
      ..writeln('=== Relatório de Sondagem MGA Control ===')
      ..writeln('Modelo configurado: $modelName')
      ..writeln('URL alvo: $targetUrl')
      ..writeln('Data/hora: ${checkedAt.toIso8601String()}')
      ..writeln('Alcançável: ${reachable ? 'Sim' : 'Não'}');

    if (statusCode != null) buf.writeln('HTTP Status: $statusCode');
    if (latencyMs != null) buf.writeln('Latência HTTP: $latencyMs ms');
    if (serverHeader != null) buf.writeln('Server: $serverHeader');
    if (pageTitle != null) buf.writeln('Título HTML: $pageTitle');
    if (detectedPlatform != null) buf.writeln('Plataforma detectada: $detectedPlatform');
    if (authHint != null) buf.writeln('Autenticação detectada: $authHint');
    buf.writeln('API ubus (OpenWrt): ${ubusAvailable ? 'Sim' : 'Não'}');

    if (detectedEndpoints.isNotEmpty) {
      buf.writeln('Endpoints responsivos: ${detectedEndpoints.join(', ')}');
    }

    final safeHeaders = headers.entries
        .where((e) => !redactedHeaders.contains(e.key.toLowerCase()))
        .toList();
    if (safeHeaders.isNotEmpty) {
      buf.writeln('Cabeçalhos seguros:');
      for (final entry in safeHeaders) {
        buf.writeln('  ${entry.key}: ${entry.value}');
      }
    }

    if (errorMessage != null) {
      buf.writeln('Erro: $errorMessage');
    }
    buf.writeln('=========================================');
    return buf.toString();
  }
}

class PingSample {
  const PingSample({
    required this.sequence,
    required this.host,
    required this.success,
    required this.method,
    this.latencyMs,
    this.error,
  });

  final int sequence;
  final String host;
  final bool success;
  final String method; // 'ICMP' or 'TCP'
  final double? latencyMs;
  final String? error;
}

class PingSummary {
  const PingSummary({
    required this.host,
    required this.samples,
  });

  final String host;
  final List<PingSample> samples;

  int get sent => samples.length;
  int get received => samples.where((s) => s.success && s.latencyMs != null).length;
  double get packetLossPct => sent == 0 ? 0 : ((sent - received) / sent) * 100;

  double? get minMs {
    final values = samples.where((s) => s.success && s.latencyMs != null).map((s) => s.latencyMs!).toList();
    if (values.isEmpty) return null;
    values.sort();
    return values.first;
  }

  double? get maxMs {
    final values = samples.where((s) => s.success && s.latencyMs != null).map((s) => s.latencyMs!).toList();
    if (values.isEmpty) return null;
    values.sort();
    return values.last;
  }

  double? get avgMs {
    final values = samples.where((s) => s.success && s.latencyMs != null).map((s) => s.latencyMs!).toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? get jitterMs {
    final values = samples.where((s) => s.success && s.latencyMs != null).map((s) => s.latencyMs!).toList();
    if (values.length < 2) return null;
    double diffSum = 0;
    for (var i = 1; i < values.length; i++) {
      diffSum += (values[i] - values[i - 1]).abs();
    }
    return diffSum / (values.length - 1);
  }
}
