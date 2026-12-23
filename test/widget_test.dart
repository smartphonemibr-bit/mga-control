import 'package:flutter/widgets.dart' show ListView;
import 'package:flutter_test/flutter_test.dart';
import 'package:mga_router_app/main.dart';
import 'package:mga_router_app/models/diagnostics_models.dart';
import 'package:mga_router_app/models/router_config.dart';
import 'package:mga_router_app/models/wifi_profile.dart';
import 'package:mga_router_app/screens/diagnostics_screen.dart';
import 'package:mga_router_app/services/router_client.dart';
import 'package:mga_router_app/state/app_controller.dart';

void main() {
  group('RouterConfig', () {
    test('builds default baseUrl and subnetPrefix for 192.168.0.1', () {
      const cfg = RouterConfig();
      expect(cfg.baseUrl, 'http://192.168.0.1');
      expect(cfg.subnetPrefix, '192.168.0');
    });

    test('includes custom port and https scheme when configured', () {
      const cfg = RouterConfig(host: '192.168.1.1', port: 8443, useHttps: true);
      expect(cfg.baseUrl, 'https://192.168.1.1:8443');
      expect(cfg.subnetPrefix, '192.168.1');
    });

    test('round-trips json serialization', () {
      const original = RouterConfig(
        host: '192.168.0.1',
        port: 80,
        useHttps: false,
        adapterMode: RouterAdapterMode.openWrtUbus,
        demoModeFallback: false,
        modelName: 'Technicolor MGA5331CLB',
      );
      final restored = RouterConfig.fromJson(original.toJson());
      expect(restored.host, original.host);
      expect(restored.adapterMode, RouterAdapterMode.openWrtUbus);
      expect(restored.demoModeFallback, false);
    });
  });

  group('WifiProfile', () {
    test('escapes special characters in WIFI QR payload', () {
      const profile = WifiProfile(
        id: 't1',
        label: 'Teste',
        band: '5 GHz',
        ssid: 'Casa;WiFi:5G',
        password: r's3nha,com\barra',
        security: 'WPA3/WPA2',
      );
      expect(
        profile.qrPayload,
        r'WIFI:T:WPA;S:Casa\;WiFi\:5G;P:s3nha\,com\\barra;H:false;;',
      );
    });

    test('uses nopass when security is Open', () {
      const profile = WifiProfile(
        id: 't2',
        label: 'Visitantes',
        band: '2.4 GHz',
        ssid: 'Convidados',
        password: '',
        security: 'Open',
      );
      expect(profile.qrPayload, 'WIFI:T:nopass;S:Convidados;P:;H:false;;');
    });
  });

  group('PingSummary', () {
    test('calculates min, max, avg, jitter, and packet loss', () {
      const summary = PingSummary(
        host: '192.168.0.1',
        samples: [
          PingSample(sequence: 1, host: '192.168.0.1', success: true, method: 'ICMP', latencyMs: 10),
          PingSample(sequence: 2, host: '192.168.0.1', success: true, method: 'ICMP', latencyMs: 20),
          PingSample(sequence: 3, host: '192.168.0.1', success: false, method: 'ICMP'),
          PingSample(sequence: 4, host: '192.168.0.1', success: true, method: 'ICMP', latencyMs: 30),
        ],
      );
      expect(summary.sent, 4);
      expect(summary.received, 3);
      expect(summary.packetLossPct, 25);
      expect(summary.minMs, 10);
      expect(summary.maxMs, 30);
      expect(summary.avgMs, 20);
      expect(summary.jitterMs, 10);
    });
  });

  group('RouterProbeResult.toSanitizedReport', () {
    test('includes fingerprint fields and redacts sensitive headers', () {
      final result = RouterProbeResult(
        reachable: true,
        checkedAt: DateTime.utc(2026, 12, 23, 12, 0),
        targetUrl: 'http://192.168.0.1',
        statusCode: 200,
        latencyMs: 14,
        serverHeader: 'nginx',
        pageTitle: 'Technicolor Gateway',
        authHint: 'SRP / Sessão (Technicolor)',
        detectedPlatform: 'Technicolor / Vantiva WebUI',
        ubusAvailable: true,
        detectedEndpoints: const ['/ubus (JSON-RPC)', '/modals/gateway-modal.lp (302)'],
        headers: const {
          'server': 'nginx',
          'set-cookie': 'sessionID=SUPER_SECRET',
          'authorization': 'Bearer SECRET_TOKEN',
          'x-csrf-token': 'CSRF_SECRET',
          'content-type': 'text/html',
        },
      );

      final report = result.toSanitizedReport();
      expect(report, contains('http://192.168.0.1'));
      expect(report, contains('Technicolor Gateway'));
      expect(report, contains('/ubus (JSON-RPC)'));
      expect(report, contains('content-type: text/html'));
      expect(report, isNot(contains('SUPER_SECRET')));
      expect(report, isNot(contains('SECRET_TOKEN')));
      expect(report, isNot(contains('CSRF_SECRET')));
    });
  });

  test('formats router uptime in days, hours, and minutes', () {
    final c = AppController();
    c.uptimeSeconds = 2 * 86400 + 3 * 3600 + 15 * 60;
    expect(c.formattedUptime, '2d 3h 15m');
    c.uptimeSeconds = 4 * 3600 + 5 * 60;
    expect(c.formattedUptime, '4h 5m');
    c.uptimeSeconds = 42 * 60;
    expect(c.formattedUptime, '42m');
    c.dispose();
  });

  testWidgets('renders MGA Control dashboard and switches tabs', (tester) async {
    final controller = AppController();
    controller.initialized = true;
    controller.devices = RouterClient().demoDevices('192.168.0');
    controller.isShowingDemoDevices = true;

    await tester.pumpWidget(MgaRouterApp(controller: controller));
    expect(find.text('MGA Control'), findsOneWidget);
    expect(find.text('http://192.168.0.1'), findsOneWidget);

    await tester.tap(find.text('Wi-Fi'));
    await tester.pumpAndSettle();
    expect(find.text('Rede Principal 5 GHz'), findsOneWidget);

    await tester.tap(find.text('Diagnóstico'));
    await tester.pumpAndSettle();
    expect(find.text('Ping e Latência'), findsOneWidget);

    await tester.drag(
      find.descendant(
        of: find.byType(DiagnosticsScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reiniciar MGA5331CLB'), findsOneWidget);

    controller.dispose();
  });
}
