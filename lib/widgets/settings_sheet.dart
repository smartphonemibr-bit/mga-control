import 'package:material_ui/material_ui.dart';

import '../models/router_config.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

Future<void> showSettingsSheet(BuildContext context, AppController controller) {
  final hostCtrl = TextEditingController(text: controller.config.host);
  final portCtrl = TextEditingController(text: '${controller.config.port}');
  final modelCtrl = TextEditingController(text: controller.config.modelName);
  var useHttps = controller.config.useHttps;
  var demoFallback = controller.config.demoModeFallback;
  var adapterMode = controller.config.adapterMode;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.tune, color: AppColors.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Configurações do Roteador',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Modelo do roteador',
                    prefixIcon: Icon(Icons.router_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: hostCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Endereço IP do gateway',
                          hintText: '192.168.0.1',
                          prefixIcon: Icon(Icons.lan_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 1,
                      child: TextField(
                        controller: portCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Porta',
                          hintText: '80',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<RouterAdapterMode>(
                  initialValue: adapterMode,
                  decoration: const InputDecoration(
                    labelText: 'Modo de integração',
                    prefixIcon: Icon(Icons.hub_outlined),
                  ),
                  items: RouterAdapterMode.values
                      .map(
                        (mode) => DropdownMenuItem(
                          value: mode,
                          child: Text(mode.label),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => adapterMode = val);
                  },
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar HTTPS'),
                  subtitle: const Text(
                    'Ative apenas se o painel em 192.168.0.1 usar HTTPS',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  value: useHttps,
                  onChanged: (val) {
                    setState(() {
                      useHttps = val;
                      if (val && portCtrl.text == '80') portCtrl.text = '443';
                      if (!val && portCtrl.text == '443') portCtrl.text = '80';
                    });
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dados de demonstração quando offline'),
                  subtitle: const Text(
                    'Exibe exemplos marcados como DEMO se não achar o roteador',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  value: demoFallback,
                  onChanged: (val) => setState(() => demoFallback = val),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final host = hostCtrl.text.trim().isEmpty
                          ? '192.168.0.1'
                          : hostCtrl.text.trim();
                      final defaultPort = useHttps ? 443 : 80;
                      final port = int.tryParse(portCtrl.text.trim()) ?? defaultPort;
                      Navigator.of(ctx).pop();
                      await controller.updateConfig(
                        controller.config.copyWith(
                          host: host,
                          port: port,
                          useHttps: useHttps,
                          adapterMode: adapterMode,
                          demoModeFallback: demoFallback,
                          modelName: modelCtrl.text.trim().isEmpty
                              ? 'Technicolor MGA5331CLB'
                              : modelCtrl.text.trim(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Salvar e testar conexão'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await controller.resetAllData();
                    },
                    icon: const Icon(Icons.restore, color: AppColors.warning),
                    label: const Text(
                      'Restaurar padrões do app',
                      style: TextStyle(color: AppColors.warning),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
