import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/wifi_profile.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';
import '../widgets/wifi_qr_dialog.dart';

class WifiScreen extends StatefulWidget {
  const WifiScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<WifiScreen> createState() => _WifiScreenState();
}

class _WifiScreenState extends State<WifiScreen> {
  final Set<String> _visiblePasswords = {};

  @override
  Widget build(BuildContext context) {
    final profiles = widget.controller.wifiProfiles;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.qr_code_scanner, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Salve o nome e senha das suas redes aqui para gerar QR Code instantâneo. '
                  'Para gravar mudanças no roteador, abra o painel oficial em ${widget.controller.config.baseUrl}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final profile in profiles) ...[
          _wifiCard(context, profile),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.controller.openWebPanel,
            icon: const Icon(Icons.open_in_browser_rounded),
            label: Text('Aplicar configurações Wi-Fi em ${widget.controller.config.host}'),
          ),
        ),
      ],
    );
  }

  Widget _wifiCard(BuildContext context, WifiProfile profile) {
    final revealed = _visiblePasswords.contains(profile.id);
    final accent = profile.isGuest ? AppColors.purple : AppColors.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    profile.isGuest ? Icons.group_outlined : Icons.wifi_rounded,
                    color: profile.enabled ? accent : AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        profile.band,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: profile.enabled,
                  onChanged: (v) {
                    widget.controller.updateWifiProfile(profile.copyWith(enabled: v));
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: profile.enabled ? 'ATIVA' : 'DESATIVADA',
                  color: profile.enabled ? AppColors.success : AppColors.textMuted,
                  dot: true,
                ),
                StatusBadge(label: profile.security, color: accent),
                if (profile.hidden)
                  const StatusBadge(label: 'OCULTA', color: AppColors.warning),
                if (profile.bandwidthLimitMbps != null)
                  StatusBadge(
                    label: 'LIMITE ${profile.bandwidthLimitMbps} Mbps',
                    color: AppColors.purple,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _infoRow(
              label: 'SSID (Nome da rede)',
              value: profile.ssid,
              trailing: IconButton(
                icon: const Icon(Icons.copy, size: 18),
                tooltip: 'Copiar SSID',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: profile.ssid));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nome da rede copiado')),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            _infoRow(
              label: 'Senha',
              value: profile.password.isEmpty
                  ? 'Não cadastrada'
                  : (revealed ? profile.password : '••••••••••••'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (profile.password.isNotEmpty)
                    IconButton(
                      icon: Icon(
                        revealed ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () {
                        setState(() {
                          if (revealed) {
                            _visiblePasswords.remove(profile.id);
                          } else {
                            _visiblePasswords.add(profile.id);
                          }
                        });
                      },
                    ),
                  if (profile.password.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: profile.password));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Senha copiada')),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showEditDialog(context, profile),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => showWifiQrDialog(context, profile),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                    label: const Text('QR Code'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow({
    required String label,
    required String value,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Future<void> _showEditDialog(BuildContext context, WifiProfile profile) {
    final ssidCtrl = TextEditingController(text: profile.ssid);
    final passCtrl = TextEditingController(text: profile.password);
    final limitCtrl = TextEditingController(
      text: profile.bandwidthLimitMbps?.toString() ?? '',
    );
    var security = profile.security;
    var hidden = profile.hidden;

    const securityOptions = ['WPA3/WPA2', 'WPA2-PSK', 'WPA3-SAE', 'Open'];

    return showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Editar ${profile.label}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: ssidCtrl,
                  decoration: const InputDecoration(
                    labelText: 'SSID (nome da rede)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Senha (8 a 63 caracteres)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: securityOptions.contains(security)
                      ? security
                      : securityOptions.first,
                  decoration: const InputDecoration(labelText: 'Segurança'),
                  items: securityOptions
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => security = v);
                  },
                ),
                if (profile.isGuest) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Limite de banda (Mbps, opcional)',
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Rede oculta'),
                  value: hidden,
                  onChanged: (v) => setDialogState(() => hidden = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final parsedLimit = int.tryParse(limitCtrl.text.trim());
                Navigator.of(ctx).pop();
                await widget.controller.updateWifiProfile(
                  profile.copyWith(
                    ssid: ssidCtrl.text.trim().isEmpty
                        ? profile.ssid
                        : ssidCtrl.text.trim(),
                    password: passCtrl.text,
                    security: security,
                    hidden: hidden,
                    bandwidthLimitMbps: parsedLimit,
                    clearBandwidthLimit: limitCtrl.text.trim().isEmpty,
                  ),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Perfil salvo para QR Code. Aplique também no Painel Web do roteador se alterou a senha.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
