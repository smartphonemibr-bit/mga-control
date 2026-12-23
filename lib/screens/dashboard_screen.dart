import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final probe = controller.lastProbe;
    final online = probe?.reachable == true;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: controller.probeRouter,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _buildHeroCard(context, online),
          const SizedBox(height: 16),
          _buildQuickMetrics(),
          const SizedBox(height: 16),
          _buildQuickActions(context),
          const SizedBox(height: 16),
          _buildLedGuideCard(),
          const SizedBox(height: 16),
          _buildFirmwareInfoCard(),
        ],
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context, bool online) {
    final probe = controller.lastProbe;
    final statusColor = online ? AppColors.success : AppColors.warning;
    final statusLabel = controller.isProbing
        ? 'VERIFICANDO'
        : (online ? 'ROTEADOR ONLINE' : 'FORA DA REDE / DEMO');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.22),
            AppColors.surface,
            AppColors.surfaceElevated,
          ],
        ),
        border: Border.all(
          color: online
              ? AppColors.primary.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.router_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.config.modelName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      controller.config.baseUrl,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(label: statusLabel, color: statusColor, dot: true),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _miniInfo(
                  'Latência HTTP',
                  online && probe?.latencyMs != null
                      ? '${probe!.latencyMs} ms'
                      : '--',
                ),
              ),
              Expanded(
                child: _miniInfo(
                  'Seu IP local',
                  controller.localInterface?.ip ?? 'Sem Wi-Fi',
                ),
              ),
              Expanded(
                child: _miniInfo(
                  'Plataforma',
                  probe?.detectedPlatform ?? '5G / Wi-Fi 6',
                ),
              ),
            ],
          ),
          if (controller.wanIp != null || controller.formattedUptime != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (controller.wanIp != null)
                  Expanded(child: _miniInfo('IP WAN (Operadora)', controller.wanIp!)),
                if (controller.formattedUptime != null)
                  Expanded(child: _miniInfo('Tempo ligado', controller.formattedUptime!)),
              ],
            ),
          ],
          if (!online && probe?.errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Conecte o celular ao Wi-Fi do ${controller.config.modelName} para acessar ${controller.config.baseUrl} em tempo real.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _miniInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickMetrics() {
    final activeWifi = controller.wifiProfiles.where((p) => p.enabled).length;
    return Row(
      children: [
        Expanded(
          child: _metricTile(
            icon: Icons.devices_rounded,
            color: AppColors.primary,
            value: '${controller.onlineCount}',
            label: controller.isShowingDemoDevices ? 'Ativos (Demo)' : 'Ativos na LAN',
            onTap: () => controller.setTab(1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _metricTile(
            icon: Icons.block_rounded,
            color: AppColors.danger,
            value: '${controller.blockedCount}',
            label: 'Bloqueados',
            onTap: () => controller.setTab(1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _metricTile(
            icon: Icons.wifi_rounded,
            color: AppColors.success,
            value: '$activeWifi',
            label: 'Redes Wi-Fi',
            onTap: () => controller.setTab(2),
          ),
        ),
      ],
    );
  }

  Widget _metricTile({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ações rápidas',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.35,
              children: [
                _actionButton(
                  icon: Icons.radar_rounded,
                  label: controller.isScanning ? 'Escaneando...' : 'Escanear Rede',
                  color: AppColors.primary,
                  onTap: () {
                    controller.setTab(1);
                    controller.scanLocalNetwork();
                  },
                ),
                _actionButton(
                  icon: Icons.speed_rounded,
                  label: 'Testar Ping',
                  color: AppColors.success,
                  onTap: () {
                    controller.setTab(3);
                    controller.runPingTest(host: controller.config.host);
                  },
                ),
                _actionButton(
                  icon: Icons.qr_code_2_rounded,
                  label: 'QR Code Wi-Fi',
                  color: AppColors.purple,
                  onTap: () => controller.setTab(2),
                ),
                _actionButton(
                  icon: Icons.open_in_browser_rounded,
                  label: 'Abrir ${controller.config.host}',
                  color: AppColors.warning,
                  onTap: controller.openWebPanel,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLedGuideCard() {
    const items = [
      (AppColors.primary, 'Ciano / Azul', '5G excelente ou WAN 2.5G conectada'),
      (AppColors.success, 'Verde', 'Rede 5G com sinal ótimo'),
      (AppColors.warning, 'Laranja', 'Rede 4G com sinal adequado'),
      (AppColors.danger, 'Vermelho', 'Sem sinal móvel ou SIM ausente'),
      (AppColors.textPrimary, 'Branco piscando', 'Inicializando ou atualizando firmware'),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.lightbulb_outline, color: AppColors.primary, size: 18),
                SizedBox(width: 8),
                Text(
                  'Guia rápido do LED frontal (MGA5331)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (color, title, desc) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.45),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 108,
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        desc,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFirmwareInfoCard() {
    final probe = controller.lastProbe;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sobre a integração com o MGA5331CLB',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'O app executa varredura LAN, ping/latência, QR Code Wi-Fi e sondagem HTTP reais. '
              'Como o firmware do MGA5331CLB varia por operadora, alterações avançadas (bloqueio definitivo, QoS, senha Wi-Fi e reinício) usam o painel oficial em ${controller.config.baseUrl} integrado na aba "Painel Web"${probe?.ubusAvailable == true ? ' ou OpenWrt / ubus detectado nesta rede.' : '.'}',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
