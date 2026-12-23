import 'package:material_ui/material_ui.dart';

import 'screens/dashboard_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/web_panel_screen.dart';
import 'screens/wifi_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/settings_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MgaRouterApp());
}

class MgaRouterApp extends StatefulWidget {
  const MgaRouterApp({super.key, this.controller});

  final AppController? controller;

  @override
  State<MgaRouterApp> createState() => _MgaRouterAppState();
}

class _MgaRouterAppState extends State<MgaRouterApp> {
  late final AppController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? AppController();
    if (!_controller.initialized) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MGA Control',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: _HomeShell(controller: _controller),
    );
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.controller});

  final AppController controller;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  bool _webTabVisited = false;

  static const _titles = [
    'MGA Control',
    'Dispositivos',
    'Redes Wi-Fi',
    'Diagnóstico',
    'Painel Web',
  ];

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final tab = controller.currentTab;
        if (tab == 4 && !_webTabVisited) {
          _webTabVisited = true;
        }
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titles[tab],
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${controller.config.modelName} • ${controller.config.host}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Verificar roteador',
                onPressed: controller.isProbing ? null : controller.probeRouter,
              ),
              IconButton(
                icon: const Icon(Icons.tune_rounded),
                tooltip: 'Configurações',
                onPressed: () => showSettingsSheet(context, controller),
              ),
            ],
          ),
          body: IndexedStack(
            index: tab,
            children: [
              DashboardScreen(controller: controller),
              DevicesScreen(controller: controller),
              WifiScreen(controller: controller),
              DiagnosticsScreen(controller: controller),
              _webTabVisited
                  ? WebPanelScreen(controller: controller)
                  : const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: controller.setTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Painel',
              ),
              NavigationDestination(
                icon: Icon(Icons.devices_outlined),
                selectedIcon: Icon(Icons.devices_rounded),
                label: 'Dispositivos',
              ),
              NavigationDestination(
                icon: Icon(Icons.wifi_outlined),
                selectedIcon: Icon(Icons.wifi_rounded),
                label: 'Wi-Fi',
              ),
              NavigationDestination(
                icon: Icon(Icons.speed_outlined),
                selectedIcon: Icon(Icons.speed_rounded),
                label: 'Diagnóstico',
              ),
              NavigationDestination(
                icon: Icon(Icons.language_outlined),
                selectedIcon: Icon(Icons.language_rounded),
                label: 'Painel Web',
              ),
            ],
          ),
        );
      },
    );
  }
}
