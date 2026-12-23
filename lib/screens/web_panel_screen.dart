import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class WebPanelScreen extends StatefulWidget {
  const WebPanelScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<WebPanelScreen> createState() => _WebPanelScreenState();
}

class _WebPanelScreenState extends State<WebPanelScreen> {
  WebViewController? _webController;
  String _loadedUrl = '';
  double _progress = 0;
  String? _errorDescription;
  bool _desktopMode = false;

  @override
  void initState() {
    super.initState();
    _initWebView(widget.controller.config.baseUrl);
  }

  @override
  void didUpdateWidget(covariant WebPanelScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextUrl = widget.controller.config.baseUrl;
    if (nextUrl != _loadedUrl) {
      _loadUrl(nextUrl);
    }
  }

  void _initWebView(String url) {
    _loadedUrl = url;
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() => _progress = p / 100);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() => _errorDescription = null);
          },
          onWebResourceError: (err) {
            if (!mounted || err.isForMainFrame != true) return;
            setState(() {
              _errorDescription = err.description;
            });
          },
        ),
      );
    _webController = ctrl;
    _loadUrl(url);
  }

  void _loadUrl(String url) {
    _loadedUrl = url;
    setState(() {
      _errorDescription = null;
      _progress = 0;
    });
    _webController?.loadRequest(Uri.parse(url));
  }

  Future<void> _toggleDesktopMode() async {
    setState(() => _desktopMode = !_desktopMode);
    await _webController?.setUserAgent(
      _desktopMode
          ? 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36'
          : null,
    );
    await _webController?.reload();
  }

  Future<void> _openExternal() async {
    final uri = Uri.parse(widget.controller.config.baseUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir $uri no navegador.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseUrl = widget.controller.config.baseUrl;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 17),
                tooltip: 'Voltar',
                onPressed: () async {
                  if (await _webController?.canGoBack() ?? false) {
                    await _webController?.goBack();
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                tooltip: 'Recarregar',
                onPressed: () => _loadUrl(baseUrl),
              ),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    baseUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _desktopMode ? Icons.phone_android : Icons.desktop_windows_outlined,
                  size: 20,
                  color: _desktopMode ? AppColors.primary : AppColors.textSecondary,
                ),
                tooltip: _desktopMode ? 'Modo celular' : 'Modo desktop',
                onPressed: _toggleDesktopMode,
              ),
              IconButton(
                icon: const Icon(Icons.open_in_new, size: 19),
                tooltip: 'Abrir no navegador',
                onPressed: _openExternal,
              ),
            ],
          ),
        ),
        if (_progress > 0 && _progress < 1)
          LinearProgressIndicator(
            value: _progress,
            minHeight: 3,
            color: AppColors.primary,
            backgroundColor: AppColors.surface,
          ),
        Expanded(
          child: _errorDescription != null
              ? _buildErrorState(baseUrl)
              : (_webController == null
                  ? const Center(child: CircularProgressIndicator())
                  : WebViewWidget(controller: _webController!)),
        ),
      ],
    );
  }

  Widget _buildErrorState(String baseUrl) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 52,
              color: AppColors.warning,
            ),
            const SizedBox(height: 14),
            Text(
              'Não foi possível abrir $baseUrl',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Confirme que o celular está conectado ao Wi-Fi do ${widget.controller.config.modelName} '
              'e que os dados móveis não estão desviando o acesso.\n\nDetalhe: $_errorDescription',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => _loadUrl(baseUrl),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                ),
                OutlinedButton.icon(
                  onPressed: _openExternal,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir no navegador'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
