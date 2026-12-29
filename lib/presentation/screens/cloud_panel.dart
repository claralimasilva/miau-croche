// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/backup_service.dart';
import '../../data/automatic_cloud_backup.dart';
import '../../data/cloud_merge.dart';
import '../../data/cloud_attachments.dart';
import '../../data/miau_cloud.dart';
import '../app_state.dart';

/// Keep the settings route locked even if its scrollable content is rebuilt.
class CloudNavigationGuard extends StatelessWidget {
  const CloudNavigationGuard({
    super.key,
    required this.busy,
    required this.child,
  });
  final ValueListenable<bool> busy;
  final Widget child;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: busy,
    child: child,
    builder: (context, locked, child) =>
        PopScope(canPop: !locked, child: child!),
  );
}

class CloudPanel extends StatefulWidget {
  const CloudPanel({
    super.key,
    required this.state,
    required this.readWidgets,
    this.onBusyChanged,
  });
  final CrochetAppState state;
  final Future<void> Function() readWidgets;
  final ValueChanged<bool>? onBusyChanged;
  @override
  State<CloudPanel> createState() => _CloudPanelState();
}

class _CloudPanelState extends State<CloudPanel> {
  final client = http.Client();
  late final cloud = MiauCloud(client);
  bool busy = false;
  String busyLabel = '';
  bool isError = false;
  int interval = 0;
  int? lastSync;
  Future<void> readOptions() async {
    final prefs = await SharedPreferences.getInstance();
    final user = cloud.userId;
    if (mounted) {
      setState(() {
        interval = user == null ? 0 : cloudInterval(prefs, user);
        lastSync = user == null ? null : prefs.getInt(cloudLastKey(user));
        status = prefs.getString(cloudStatusKey) ?? '';
        isError = false;
      });
    }
  }

  String status = '';
  @override
  void initState() {
    super.initState();
    loadSession();
  }

  Future<void> loadSession() async {
    try {
      await cloud.readSession();
      await readOptions();
    } catch (_) {
      if (mounted) {
        setState(() {
          status = 'Não foi possível ler a sessão.';
          isError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<void> run(
    Future<void> Function() action, {
    String label = 'Processando...',
  }) async {
    if (busy) return;
    if (cloudOperationBusy) {
      setState(() {
        status = 'Backup em andamento. Tente novamente.';
        isError = true;
      });
      return;
    }
    cloudOperationBusy = true;
    widget.onBusyChanged?.call(true);
    setState(() {
      busy = true;
      busyLabel = label;
      status = '';
      isError = false;
    });
    try {
      await cloud.readSession();
      await action();
    } on CloudFailure catch (e) {
      if (mounted) {
        setState(() {
          status = e.message;
          isError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          status = 'Não foi possível concluir. Confira a conexão e os dados.';
          isError = true;
        });
      }
    } finally {
      cloudOperationBusy = false;
      widget.onBusyChanged?.call(false);
      if (mounted) {
        setState(() {
          busy = false;
          busyLabel = '';
        });
      }
    }
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ==
      true;
  Future<void> showLoginSuccess() async {
    await readOptions();
    if (!mounted) return;
    setState(() => status = 'Conta Miau conectada com sucesso!');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Conta Miau conectada com sucesso!')),
    );
  }

  Future<void> verifyEmail(String email) async {
    while (true) {
      if (!mounted) return;
      String token = '';
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirmar e-mail'),
          content: TextField(
            keyboardType: TextInputType.number,
            onChanged: (v) => token = v.trim(),
            decoration: const InputDecoration(
              labelText: 'Código de seis dígitos',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'resend'),
              child: const Text('Reenviar código'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'verify'),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      if (choice == 'resend') {
        await cloud.resendConfirmation(email);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Novo código enviado.')));
        continue;
      }
      if (!RegExp(r'^\d{6}$').hasMatch(token)) {
        throw const CloudFailure('Informe os seis dígitos do código.');
      }
      await cloud.confirmEmail(email, token);
      return;
    }
  }

  Future<void> confirmExistingEmail() async {
    String email = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Conta Miau'),
        content: TextField(
          keyboardType: TextInputType.emailAddress,
          onChanged: (v) => email = v.trim(),
          decoration: const InputDecoration(labelText: 'E-mail'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted && email.isNotEmpty) {
      await verifyEmail(email);
      if (cloud.userId != null) await showLoginSuccess();
    }
  }

  Future<void> login(bool create) async {
    String email = '', password = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(create ? 'Criar Conta Miau' : 'Entrar na Conta Miau'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              keyboardType: TextInputType.emailAddress,
              onChanged: (v) => email = v,
              decoration: const InputDecoration(labelText: 'E-mail'),
            ),
            TextField(
              obscureText: true,
              onChanged: (v) => password = v,
              decoration: const InputDecoration(labelText: 'Senha'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (create) {
      final signed = await cloud.signUp(email.trim(), password);
      if (!signed && mounted) {
        await verifyEmail(email.trim());
      }
    } else {
      await cloud.signIn(email.trim(), password);
    }
    if (cloud.userId != null) await showLoginSuccess();
  }

  Future<Map<String, dynamic>> snapshot() => cloudSnapshot(widget.state);

  Future<void> sync() async {
    await widget.readWidgets();
    final local = await snapshot();
    final prefs = await SharedPreferences.getInstance();
    final key = 'miau_croche.cloud.base.${cloud.userId}';
    final raw = prefs.getString(key);
    final base = raw == null
        ? null
        : withoutWidgetCheckpoints(jsonDecode(raw) as Map<String, dynamic>);
    final remote = await cloud.fetch();
    if (!mounted) return;
    if (remote == null && base != null) {
      if (!await confirm(
        'Backup removido na nuvem',
        'Deseja criar uma nova cópia a partir dos dados deste aparelho?',
      )) {
        return;
      }
    }
    var result = local;
    if (remote != null) {
      final decoded = CrochetBackup.decode(jsonEncode(remote.payload));
      if (decoded.data.sessions.any((s) => s.endedAt == null)) {
        throw const CloudFailure('Backup remoto contém uma sessão ativa.');
      }
      validateCloudAttachments(remote.payload);
      final plan = CrochetCloudMerge(
        local,
        withoutWidgetCheckpoints(remote.payload),
        base: base,
      );
      result = plan.resolve();
      final choices = <String>{};
      for (final conflict in List<String>.of(plan.conflicts)) {
        if (!mounted) return;
        final choice = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Alterações em conflito'),
            content: Text(conflict),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Neste aparelho'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Na nuvem'),
              ),
            ],
          ),
        );
        if (choice == null) return;
        if (choice) choices.add(conflict);
      }
      result = plan.resolve(remoteChoices: choices);
    }
    validateCloudCounters(result);
    validateCloudAttachments(result);
    if (!mounted) return;
    if (!await confirm(
      'Sincronizar dados?',
      'As alterações escolhidas serão aplicadas neste aparelho e na nuvem.',
    )) {
      return;
    }
    await widget.readWidgets();
    if (!sameCloudValue(local, await snapshot())) {
      throw const CloudFailure('Os dados mudaram. Tente novamente.');
    }
    if (!mounted) return;
    if (remote == null || !sameCloudValue(remote.payload, result)) {
      await cloud.upload(result, expectedRevision: remote?.revision);
    }
    await widget.readWidgets();
    if (!sameCloudValue(local, await snapshot())) {
      throw const CloudFailure(
        'Os dados locais mudaram. Sincronize novamente.',
      );
    }
    if (!mounted) return;
    final backup = await restoreCloudAttachments(
      withLocalWidgetCheckpoints(
        result,
        Map<String, dynamic>.from(
          CrochetBackup(
            data: widget.state.createBackupSnapshot(),
            createdAt: DateTime.now(),
          ).toJson(),
        ),
      ),
    );
    await widget.readWidgets();
    if (!sameCloudValue(local, await snapshot())) {
      throw const CloudFailure(
        'Os dados locais mudaram. Sincronize novamente.',
      );
    }
    if (!mounted) return;
    await widget.state.restoreBackup(backup.data, merge: false);
    await prefs.setString(key, jsonEncode(result));
    final user = cloud.userId;
    if (user != null) await recordCloudSuccess(prefs, user);
    if (mounted) {
      setState(() {
        lastSync = user == null ? null : prefs.getInt(cloudLastKey(user));
        status = 'Dados sincronizados.';
      });
    }
  }

  Future<void> removeBackup() async {
    if (!await confirm(
      'Excluir backup do Miau Crochê?',
      'Os dados locais e dos outros aplicativos serão mantidos.',
    )) {
      return;
    }
    final remote = await cloud.fetch();
    if (remote != null) await cloud.delete(remote.revision);
    final prefs = await SharedPreferences.getInstance();
    final user = cloud.userId;
    if (user != null) {
      await prefs.setInt(cloudIntervalKey(user), 0);
      await prefs.remove(cloudLastKey(user));
      await prefs.remove(cloudAttemptKey(user));
      if (mounted) {
        setState(() {
          interval = 0;
          lastSync = null;
        });
      }
    }
    if (mounted) setState(() => status = 'Backup removido.');
  }

  Future<void> removeAccount() async {
    String phrase = '', password = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir Conta Miau de todos os aplicativos?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Digite EXCLUIR CONTA MIAU e sua senha. Os dados locais serão mantidos.',
            ),
            TextField(onChanged: (v) => phrase = v),
            TextField(obscureText: true, onChanged: (v) => password = v),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir conta'),
          ),
        ],
      ),
    );
    if (ok != true || phrase != 'EXCLUIR CONTA MIAU') return;
    await cloud.deleteAccount(password);
    if (mounted) setState(() => status = 'Conta excluída.');
  }

  Widget _buildStatusFeedback(ColorScheme colors) {
    if (busy) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                busyLabel.isEmpty ? 'Processando...' : busyLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (status.isEmpty) return const SizedBox.shrink();
    final bg = isError
        ? colors.errorContainer
        : colors.primaryContainer.withValues(alpha: 0.55);
    final fg = isError ? colors.onErrorContainer : colors.onPrimaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.info_outline_rounded,
              size: 18,
              color: fg,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(status, style: TextStyle(fontSize: 13, color: fg)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.cloud_outlined),
        title: const Text('Conta e backup'),
        subtitle: Text(
          cloud.userId == null
              ? 'Opcional • use o app offline'
              : 'Conta conectada • ${cloud.email ?? ''}',
        ),
        trailing: cloud.userId == null
            ? null
            : Icon(Icons.check_circle_outline, color: colors.primary),
        children: [
          if (cloud.userId == null) ...[
            _buildStatusFeedback(colors),
            ListTile(
              leading: const Icon(Icons.login_rounded),
              title: const Text('Entrar'),
              enabled: !busy,
              onTap: () =>
                  run(() => login(false), label: 'Entrando na Conta Miau...'),
            ),
            ListTile(
              leading: const Icon(Icons.person_add_outlined),
              title: const Text('Criar conta'),
              enabled: !busy,
              onTap: () =>
                  run(() => login(true), label: 'Criando Conta Miau...'),
            ),
            ListTile(
              leading: const Icon(Icons.mark_email_read_outlined),
              title: const Text('Confirmar e-mail ou reenviar código'),
              enabled: !busy,
              onTap: () =>
                  run(confirmExistingEmail, label: 'Confirmando e-mail...'),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => run(sync, label: 'Sincronizando dados...'),
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sincronizar e restaurar'),
                ),
              ),
            ),
            _buildStatusFeedback(colors),
            if (lastSync != null)
              ListTile(
                dense: true,
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('Última sincronização neste aparelho'),
                subtitle: Text(
                  DateFormat(
                    'dd/MM/yyyy HH:mm',
                  ).format(DateTime.fromMillisecondsSinceEpoch(lastSync!)),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.autorenew_rounded),
              title: const Text('Frequência do backup'),
              subtitle: Text(
                interval == 0 ? 'Somente manual' : 'A cada $interval dias',
              ),
              trailing: const Icon(Icons.chevron_right),
              enabled: !busy,
              onTap: () => run(() async {
                final chosen = await showDialog<int>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: const Text('Frequência do backup'),
                    children: [
                      for (final days in cloudIntervals)
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(ctx, days),
                          child: Text(
                            days == 0 ? 'Somente manual' : 'A cada $days dias',
                          ),
                        ),
                    ],
                  ),
                );
                final user = cloud.userId;
                if (chosen == null || user == null) return;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setInt(cloudIntervalKey(user), chosen);
                await prefs.remove(cloudAttemptKey(user));
                if (mounted) setState(() => interval = chosen);
              }, label: 'Salvando frequência...'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                interval == 0
                    ? 'Sincronize quando desejar.'
                    : 'O backup ocorre ao usar o app após o prazo, depois da primeira sincronização manual. Conflitos exigem confirmação.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ),
            const Divider(height: 20, indent: 16, endIndent: 16),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sair'),
              enabled: !busy,
              onTap: () => run(cloud.signOut, label: 'Saindo da conta...'),
            ),
            const Divider(height: 20, indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Exclusão',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.error,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: Icon(Icons.cloud_off_outlined, color: colors.error),
              title: Text(
                'Excluir backup deste app',
                style: TextStyle(color: colors.error),
              ),
              enabled: !busy,
              onTap: () => run(removeBackup, label: 'Excluindo backup...'),
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: colors.error),
              title: Text(
                'Excluir Conta Miau',
                style: TextStyle(color: colors.error),
              ),
              enabled: !busy,
              onTap: () => run(removeAccount, label: 'Excluindo Conta Miau...'),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
