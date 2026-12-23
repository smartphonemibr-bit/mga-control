import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/latency_chart.dart';
import '../widgets/status_badge.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  late final TextEditingController _hostCtrl;

  @override
  void initState() {
    super.initState();
    _hostCtrl = TextEditingController(text: widget.controller.pingTarget);
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final summary = c.pingSummary;
    final probe = c.lastProbe;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.network_ping_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Ping e Latência',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hostCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Host ou IP',
                          hintText: '192.168.0.1',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: c.isPinging
                          ? c.stopPingTest
                          : () => c.runPingTest(host: _hostCtrl.text),
                      icon: Icon(
                        c.isPinging ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        size: 18,
                      ),
                      label: Text(c.isPinging ? 'Parar' : 'Testar'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _quickTarget(c.config.host, 'Roteador'),
                    _quickTarget('1.1.1.1', 'Cloudflare DNS'),
                    _quickTarget('8.8.8.8', 'Google DNS'),
                  ],
                ),
                const SizedBox(height: 14),
                LatencyChart(samples: c.pingSamples),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statPill('Média', summary.avgMs != null ? '${summary.avgMs!.toStringAsFixed(1)} ms' : '--'),
                    const SizedBox(width: 8),
                    _statPill('Jitter', summary.jitterMs != null ? '${summary.jitterMs!.toStringAsFixed(1)} ms' : '--'),
                    const SizedBox(width: 8),
                    _statPill('Perda', summary.sent > 0 ? '${summary.packetLossPct.toStringAsFixed(0)}%' : '--'),
                  ],
                ),
                if (c.pingSamples.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: c.pingSamples.map((s) {
                      final ok = s.success && s.latencyMs != null;
                      return StatusBadge(
                        label: ok
                            ? '#${s.sequence} ${s.latencyMs!.toStringAsFixed(1)}ms (${s.method})'
                            : '#${s.sequence} Falha',
                        color: ok ? AppColors.success : AppColors.danger,
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.radar_rounded, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Sondagem HTTP do Gateway',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: c.isProbing ? null : c.probeRouter,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Sondar'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _probeRow('URL alvo', c.config.baseUrl),
                _probeRow(
                  'Status',
                  probe == null
                      ? 'Não testado'
                      : (probe.reachable
                          ? 'Online (HTTP ${probe.statusCode ?? '-'})'
                          : 'Inacessível'),
                ),
                _probeRow('Título HTML', probe?.pageTitle ?? '--'),
                _probeRow('Servidor', probe?.serverHeader ?? '--'),
                _probeRow('Autenticação', probe?.authHint ?? '--'),
                _probeRow(
                  'API OpenWrt / ubus',
                  probe?.ubusAvailable == true
                      ? (c.isUbusAuthenticated ? 'Detectada (Autenticada)' : 'Detectada')
                      : 'Não detectada',
                ),
                if (probe != null && probe.detectedEndpoints.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Rotas responsivas detectadas:',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: probe.detectedEndpoints
                        .map((e) => StatusBadge(label: e, color: AppColors.primary))
                        .toList(),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: probe == null
                        ? null
                        : () {
                            final report = probe.toSanitizedReport(
                              modelName: c.config.modelName,
                            );
                            Clipboard.setData(ClipboardData(text: report));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Relatório copiado (sem senhas ou cookies). Cole aqui para ajustar o app ao seu firmware.',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copiar relatório (sem senhas)'),
                  ),
                ),
                if (probe?.ubusAvailable == true) ...[
                  const SizedBox(height: 8),
                  if (!c.isUbusAuthenticated)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _showUbusLoginDialog(context),
                        icon: const Icon(Icons.key_outlined, size: 18),
                        label: const Text('Autenticar sessão ubus'),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: c.isSyncingUbus ? null : c.syncFromUbus,
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: Text(c.isSyncingUbus ? 'Sincronizando...' : 'Sincronizar ubus'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: c.logoutUbus,
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Sair'),
                        ),
                      ],
                    ),
                  if (c.ubusStatusMessage != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      c.ubusStatusMessage!,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.restart_alt_rounded, color: AppColors.danger, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Reiniciar Roteador',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Reinicia o ${c.config.modelName} (${c.config.host}) para limpar memória e renovar a conexão 5G/Wi-Fi. '
                  'Se o firmware não aceitar reinício via API, o app abrirá o Painel Web para você concluir.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _confirmReboot(context),
                    icon: const Icon(Icons.power_settings_new_rounded),
                    label: const Text('Reiniciar MGA5331CLB'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickTarget(String host, String label) {
    return ActionChip(
      label: Text('$label ($host)', style: const TextStyle(fontSize: 11.5)),
      onPressed: () {
        _hostCtrl.text = host;
        widget.controller.runPingTest(host: host);
      },
      backgroundColor: AppColors.surfaceElevated,
      side: const BorderSide(color: AppColors.border),
    );
  }

  Widget _statPill(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _probeRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showUbusLoginDialog(BuildContext context) {
    final userCtrl = TextEditingController(text: widget.controller.config.username);
    final passCtrl = TextEditingController();

    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Login OpenWrt / ubus'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'A senha é usada apenas na memória da sessão atual e não é gravada no aparelho.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: userCtrl,
              decoration: const InputDecoration(labelText: 'Usuário'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Senha'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res = await widget.controller.authenticateUbus(
                username: userCtrl.text,
                password: passCtrl.text,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(res.message)),
                );
              }
            },
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReboot(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar reinício'),
        content: Text(
          'A conexão Wi-Fi e 5G ficará indisponível por cerca de 1 a 3 minutos enquanto o ${widget.controller.config.modelName} reinicia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reiniciar agora'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final res = await widget.controller.rebootRouter();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        action: res.appliedOnRouter
            ? null
            : SnackBarAction(
                label: 'Painel Web',
                onPressed: widget.controller.openWebPanel,
              ),
      ),
    );
  }
}
