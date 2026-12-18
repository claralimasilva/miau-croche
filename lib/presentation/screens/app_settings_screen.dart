// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../services/app_notifications.dart';
import '../../services/app_updater.dart';
import '../../services/project_widget.dart';
import '../../services/platform_support.dart';
import '../centered_app_page.dart';
import '../widget/pwa_install_help.dart';

class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key, this.cloudPanel});
  final Widget? cloudPanel;

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  final _updater = AppUpdater();
  late final Future<PackageInfo> _packageInfo;
  ReleaseUpdate? _update;
  bool _checking = false;
  bool _updateCheckFailed = false;
  bool _downloading = false;
  double _progress = 0;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _packageInfo = PackageInfo.fromPlatform();
    if (supportsAndroidServices) _check(silent: true);
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _updateCheckFailed = false;
      _error = null;
      _status = silent ? null : 'Verificando atualizações…';
    });
    try {
      final update = await _updater.checkForUpdate();
      if (!mounted) {
        return;
      }
      setState(() {
        _update = update;
        _status = update == null
            ? (silent ? null : 'O aplicativo já está atualizado.')
            : null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _updateCheckFailed = true;
          _status = null;
          if (!silent) {
            _error = 'Não foi possível verificar: $error';
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _install() async {
    final update = _update;
    if (update == null || _downloading) return;
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
      _status = 'Baixando atualização…';
    });
    try {
      await _updater.downloadAndInstall(
        update,
        onProgress: (value) {
          if (mounted) {
            setState(() => _progress = value);
          }
        },
      );
      if (mounted) {
        setState(
          () =>
              _status = 'Download validado. Confirme a instalação no Android.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível instalar a atualização: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _pinProjectWidget() async {
    final requested = await ProjectWidget().requestPin();
    if (!mounted || requested) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'A tela inicial não aceitou o pedido. Procure Miau Crochê no menu Widgets do Android.',
        ),
      ),
    );
  }

  Future<void> _testNotification() async {
    final enabled = await AppNotifications.requestPermission();
    if (!mounted) return;
    if (!enabled) {
      setState(
        () => _error =
            'Permita notificações para receber alertas. Confira também as configurações do Android.',
      );
      return;
    }
    await AppNotifications.showTestNotification();
    if (mounted) {
      setState(() => _status = 'Notificação de teste enviada.');
    }
  }

  Future<void> _openWidgetTheme() async {
    final opened = await ProjectWidget().openThemeSettings();
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Adicione um widget à tela inicial para escolher o tema.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      CenteredAppPage(width: 760, child: _buildScaffold(context));

  Widget _buildScaffold(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Configurações')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const CrocheInstallHelp(),
        if (widget.cloudPanel != null) widget.cloudPanel!,
        if (supportsAndroidServices) ...[
          const Text(
            'Atualizações',
            style: TextStyle(
              fontFamily: 'Quicksand',
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'O aplicativo consulta um manifesto de versões, com verificação de integridade e sem interromper seu uso.',
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_update == null)
                    Text(
                      _checking
                          ? 'Verificando atualizações…'
                          : _updateCheckFailed
                          ? 'Não foi possível verificar a versão.'
                          : 'Nenhuma atualização disponível.',
                    )
                  else ...[
                    Text(
                      'Versão ${_update!.version}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (_update!.notes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(_update!.notes),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _downloading ? null : _install,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        _downloading ? 'Baixando…' : 'Baixar e instalar',
                      ),
                    ),
                  ],
                  if (_downloading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: _progress == 0 ? null : _progress,
                    ),
                    Text('${(_progress * 100).round()}%'),
                  ],
                  OutlinedButton.icon(
                    onPressed: _checking || _downloading
                        ? null
                        : () => _check(),
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      _checking ? 'Verificando…' : 'Verificar atualizações',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Tema do widget'),
              subtitle: const Text('Novelo, Etiqueta ou Patinhas'),
              onTap: _openWidgetTheme,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.widgets_outlined),
              title: const Text('Adicionar widget'),
              subtitle: const Text(
                'Mostra os pontos do projeto na tela inicial.',
              ),
              onTap: _pinProjectWidget,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Notificações',
            style: TextStyle(
              fontFamily: 'Quicksand',
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'O Miau Crochê usa um canal próprio com som e vibração. Você pode testar o alerta abaixo.',
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.notifications_active_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: const Text('Testar notificação'),
              subtitle: const Text(
                'O Android pode solicitar permissão para exibir notificações.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _testNotification,
            ),
          ),
          if (_status != null) ...[const SizedBox(height: 12), Text(_status!)],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
        const SizedBox(height: 22),
        const Text(
          'Sobre',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(
                  Icons.pets_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Miau Crochê',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Feito por: Clara Cavalcante',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                FutureBuilder<PackageInfo>(
                  future: _packageInfo,
                  builder: (context, snapshot) => Text(
                    'Versão ${snapshot.data?.version ?? '—'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
