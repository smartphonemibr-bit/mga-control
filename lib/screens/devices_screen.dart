import 'package:material_ui/material_ui.dart';

import '../models/connected_device.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';

enum _DeviceFilter { all, online, blocked, priority }

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  _DeviceFilter _filter = _DeviceFilter.all;
  String _query = '';

  List<ConnectedDevice> get _filtered {
    return widget.controller.devices.where((d) {
      if (_filter == _DeviceFilter.online && (!d.online || d.blocked)) return false;
      if (_filter == _DeviceFilter.blocked && !d.blocked) return false;
      if (_filter == _DeviceFilter.priority && !d.priority) return false;

      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return d.displayName.toLowerCase().contains(q) ||
            d.ip.toLowerCase().contains(q) ||
            (d.mac?.toLowerCase().contains(q) ?? false) ||
            (d.vendor?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final items = _filtered;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nome, IP ou fabricante',
                        prefixIcon: Icon(Icons.search, size: 20),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: c.isScanning ? null : c.scanLocalNetwork,
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: Text(c.isScanning ? 'Buscando' : 'Escanear'),
                  ),
                ],
              ),
              if (c.isScanning) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: c.scanProgress > 0 ? c.scanProgress : null,
                    backgroundColor: AppColors.surfaceElevated,
                    color: AppColors.primary,
                    minHeight: 5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Varrendo sub-rede ${c.config.subnetPrefix}.0/24 (${(c.scanProgress * 100).round()}%)',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip(_DeviceFilter.all, 'Todos (${c.devices.length})'),
                    _filterChip(_DeviceFilter.online, 'Ativos (${c.onlineCount})'),
                    _filterChip(_DeviceFilter.blocked, 'Bloqueados (${c.blockedCount})'),
                    _filterChip(_DeviceFilter.priority, 'Prioridade (${c.priorityCount})'),
                  ],
                ),
              ),
              if (c.isShowingDemoDevices) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.science_outlined, color: AppColors.warning, size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Exibindo dispositivos de exemplo (DEMO). Conecte ao Wi-Fi do roteador e toque em "Escanear" para buscar sua rede real.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.devices_other_rounded,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Nenhum dispositivo encontrado com este filtro.',
                          style: TextStyle(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: c.scanLocalNetwork,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Escanear novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) => _deviceTile(ctx, items[i]),
                ),
        ),
      ],
    );
  }

  Widget _filterChip(_DeviceFilter value, String label) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: AppColors.primary.withValues(alpha: 0.22),
        backgroundColor: AppColors.surface,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _deviceTile(BuildContext context, ConnectedDevice d) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openDeviceSheet(context, d),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: d.blocked
                ? AppColors.danger.withValues(alpha: 0.45)
                : (d.priority
                    ? AppColors.primary.withValues(alpha: 0.45)
                    : AppColors.border),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (d.blocked ? AppColors.danger : AppColors.primary)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _deviceIcon(d.kind),
                color: d.blocked ? AppColors.danger : AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          d.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (d.source == DeviceSource.demo) ...[
                        const SizedBox(width: 6),
                        const StatusBadge(label: 'DEMO', color: AppColors.warning),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${d.ip} • ${d.connectionLabel}${d.latencyMs != null ? ' • ${d.latencyMs} ms' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (d.blocked)
                        const StatusBadge(label: 'BLOQUEADO', color: AppColors.danger),
                      if (d.priority)
                        const StatusBadge(label: 'PRIORIDADE', color: AppColors.primary),
                      if (d.bandwidthLimitMbps != null)
                        StatusBadge(
                          label: 'LIMITE ${d.bandwidthLimitMbps} Mbps',
                          color: AppColors.purple,
                        ),
                      if (d.rxMbps != null)
                        Text(
                          '↓ ${d.rxMbps!.toStringAsFixed(1)} Mbps  ↑ ${(d.txMbps ?? 0).toStringAsFixed(1)} Mbps',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  IconData _deviceIcon(DeviceKind kind) {
    switch (kind) {
      case DeviceKind.phone:
        return Icons.smartphone_rounded;
      case DeviceKind.laptop:
        return Icons.laptop_mac_rounded;
      case DeviceKind.tv:
        return Icons.tv_rounded;
      case DeviceKind.iot:
        return Icons.sensors_rounded;
      case DeviceKind.console:
        return Icons.sports_esports_rounded;
      case DeviceKind.router:
        return Icons.router_rounded;
      case DeviceKind.unknown:
        return Icons.device_unknown_rounded;
    }
  }

  Future<void> _openDeviceSheet(BuildContext context, ConnectedDevice device) {
    final nameCtrl = TextEditingController(text: device.customName ?? '');
    var blocked = device.blocked;
    var priority = device.priority;
    var hasLimit = device.bandwidthLimitMbps != null;
    var limitMbps = (device.bandwidthLimitMbps ?? 50).toDouble();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + inset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(_deviceIcon(device.kind), color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              device.displayName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${device.ip}${device.mac != null ? ' • ${device.mac}' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Apelido personalizado',
                      hintText: 'Ex.: Celular do João',
                      prefixIcon: Icon(Icons.edit_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Bloquear acesso à internet'),
                    subtitle: const Text(
                      'Marca o dispositivo como bloqueado e facilita aplicar no painel oficial',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                    value: blocked,
                    activeThumbColor: AppColors.danger,
                    onChanged: (v) => setSheetState(() => blocked = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Prioridade de tráfego (QoS)'),
                    subtitle: const Text(
                      'Ideal para console, PC de trabalho ou chamadas de vídeo',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                    value: priority,
                    onChanged: (v) => setSheetState(() => priority = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Limitar velocidade de banda'),
                    subtitle: Text(
                      hasLimit
                          ? 'Meta definida: ${limitMbps.round()} Mbps'
                          : 'Sem limite configurado',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    value: hasLimit,
                    onChanged: (v) => setSheetState(() => hasLimit = v),
                  ),
                  if (hasLimit) ...[
                    Slider(
                      value: limitMbps,
                      min: 5,
                      max: 300,
                      divisions: 59,
                      label: '${limitMbps.round()} Mbps',
                      activeColor: AppColors.purple,
                      onChanged: (v) => setSheetState(() => limitMbps = v),
                    ),
                  ],
                  if (device.openPorts.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Portas abertas detectadas: ${device.openPorts.join(', ')}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.controller.setTab(3);
                            widget.controller.runPingTest(host: device.ip);
                          },
                          icon: const Icon(Icons.network_ping, size: 18),
                          label: const Text('Pingar IP'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await widget.controller.saveDeviceOverride(
                              deviceId: device.id,
                              customName: nameCtrl.text,
                              blocked: blocked,
                              priority: priority,
                              bandwidthLimitMbps: hasLimit ? limitMbps.round() : null,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Regra salva no app. Para aplicar no MGA5331CLB, confirme no Painel Web.',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Abrir',
                                    onPressed: widget.controller.openWebPanel,
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('Salvar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
