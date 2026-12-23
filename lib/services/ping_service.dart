import 'dart:async';
import 'dart:io';

import '../models/diagnostics_models.dart';

class PingService {
  static final RegExp _icmpTimeRegex = RegExp(r'time[=<]\s*([\d.]+)\s*ms');

  Future<PingSample> pingOnce({
    required String host,
    required int sequence,
    int fallbackPort = 80,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    // 1) Tenta ICMP nativo via ping do sistema (funciona no Android sem root)
    final icmp = await _tryIcmpPing(
      host: host,
      sequence: sequence,
      timeoutSeconds: timeout.inSeconds.clamp(1, 5),
    );
    if (icmp != null) return icmp;

    // 2) Fallback: mede RTT via conexão TCP
    final portsToTry = fallbackPort == 80 ? const [80, 443, 53] : [fallbackPort, 443, 53];
    for (final port in portsToTry) {
      final sw = Stopwatch()..start();
      try {
        final socket = await Socket.connect(host, port, timeout: timeout);
        sw.stop();
        socket.destroy();
        final ms = sw.elapsedMicroseconds / 1000.0;
        return PingSample(
          sequence: sequence,
          host: host,
          success: true,
          method: 'TCP:$port',
          latencyMs: ms,
        );
      } catch (_) {
        // tenta próxima porta
      }
    }

    return PingSample(
      sequence: sequence,
      host: host,
      success: false,
      method: 'TCP',
      error: 'Sem resposta / timeout',
    );
  }

  Future<PingSample?> _tryIcmpPing({
    required String host,
    required int sequence,
    required int timeoutSeconds,
  }) async {
    final binary = Platform.isAndroid ? '/system/bin/ping' : 'ping';
    try {
      final result = await Process.run(
        binary,
        ['-c', '1', '-W', '$timeoutSeconds', host],
      ).timeout(Duration(seconds: timeoutSeconds + 2));

      final output = '${result.stdout}\n${result.stderr}';
      final match = _icmpTimeRegex.firstMatch(output);
      if (result.exitCode == 0 && match != null) {
        final ms = double.tryParse(match.group(1) ?? '');
        if (ms != null) {
          return PingSample(
            sequence: sequence,
            host: host,
            success: true,
            method: 'ICMP',
            latencyMs: ms,
          );
        }
      }
      if (result.exitCode != 0 && output.contains('100% packet loss')) {
        return PingSample(
          sequence: sequence,
          host: host,
          success: false,
          method: 'ICMP',
          error: 'Pacote perdido',
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
