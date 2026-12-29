// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'screens/app_settings_screen.dart';
import 'screens/crochet_details_screen.dart';
import 'screens/cloud_panel.dart';
import '../services/app_notifications.dart';
import '../services/app_updater.dart';
import '../services/counter_wake_lock.dart';
import '../services/counter_click.dart';
import '../services/project_widget.dart';
import '../services/platform_support.dart';
import 'centered_app_page.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/crochet_repository.dart';
import '../data/attachment_store.dart';
import '../data/backup_service.dart';
import '../data/automatic_cloud_backup.dart';
import '../domain/models.dart';
import 'app_state.dart';
import 'screens/counter_screen.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/recipes_screen.dart';
import 'screens/web_attachment_gallery.dart';

class MainShell extends StatefulWidget {
  const MainShell({required this.repository, super.key});
  final CrochetRepository repository;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late final CrochetAppState _state;
  final _attachments = const AttachmentStore();
  int _tab = 0;
  Timer? _cloudDebounce;
  bool _settingsOpen = false;
  bool _foreground = true;
  static const _counterSoundKey = 'miau_croche.counter_sound.v1';
  bool _counterSound = true;

  Future<void> _loadCounterSound() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() => _counterSound = prefs.getBool(_counterSoundKey) ?? true);
      }
    } catch (_) {
      // Sound is optional and never blocks counting.
    }
  }

  Future<void> _toggleCounterSound() async {
    setState(() => _counterSound = !_counterSound);
    final enabled = _counterSound;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_counterSoundKey, enabled);
    } catch (_) {
      // The current mute choice remains usable.
    }
  }

  void _counterClick() {
    if (_counterSound && _foreground && _tab == 1) {
      unawaited(playCounterClick());
    }
  }

  Future<bool> _adjustCounterWithClick(String id, bool stitches, int delta) {
    final counter = _state.counters.where((item) => item.id == id).firstOrNull;
    if (counter != null) {
      final current = stitches ? counter.stitches : counter.rows;
      if ((current + delta).clamp(0, 999999) != current) _counterClick();
    }
    return _state.adjustCounter(
      id,
      stitchesDelta: stitches ? delta : 0,
      rowsDelta: stitches ? 0 : delta,
    );
  }

  void _undoCounterWithClick(String id, bool stitches) {
    if (!_state.canUndoCounterMeasure(id, stitches)) return;
    _counterClick();
    unawaited(_state.undoCounterMeasure(id, stitches));
  }

  final _counterWakeLock = CounterWakeLock();
  bool _counterRouteCurrent = false;

  void _syncCounterWakeLock() => _counterWakeLock.setEnabled(
    _foreground && _counterRouteCurrent && _state.isLoaded && _tab == 1,
  );

  bool get _canAutoSync =>
      mounted && _foreground && !_settingsOpen && _state.isLoaded;
  void _scheduleCloudBackup() {
    _cloudDebounce?.cancel();
    if (!_canAutoSync) return;
    void check() {
      if (!_canAutoSync || _state.activeSession != null) return;
      unawaited(
        automaticCloudBackup(_state, _syncWidgetCounts, () => _canAutoSync),
      );
    }

    check();
    _cloudDebounce = Timer.periodic(
      const Duration(minutes: 15),
      (_) => check(),
    );
  }

  Future<void> _widgetSync = Future.value();
  String? _selectedCounterId;
  final _projectWidget = ProjectWidget();
  ({String? projectId, String? counterId})? _pendingWidgetLaunch;

  CrochetCounter? get _selectedCounter =>
      _state.counters
          .where((item) => item.id == _selectedCounterId)
          .firstOrNull ??
      _state.counters.firstOrNull;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _state = CrochetAppState(
      widget.repository,
      onSessionAlertChanged: AppNotifications.syncSessionLimit,
    )..addListener(_refresh);
    unawaited(_loadInitialData());
    if (supportsAndroidServices) unawaited(AppNotifications.initialize());
  }

  Future<void> _loadInitialData() async {
    if (supportsAndroidServices) {
      await _projectWidget.initialize(_queueWidgetLaunch);
    }
    if (!mounted) return;
    await _loadCounterSound();
    if (!mounted) return;
    await _state.load();
    await _syncWidgetCounts();
    if (!mounted) return;
    _scheduleCloudBackup();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _consumeWidgetLaunch();
      if (supportsAndroidServices) unawaited(_checkForUpdates());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncCounterWakeLock();
    if (_foreground && _state.isLoaded && !_settingsOpen) {
      unawaited(_syncWidgetCounts().then((_) => _scheduleCloudBackup()));
    } else {
      _cloudDebounce?.cancel();
    }
  }

  Future<void> _syncWidgetCounts() {
    if (!supportsAndroidServices) return Future.value();
    _widgetSync = _widgetSync.then((_) async {
      final counts = await _projectWidget.readCounts();
      if (!mounted) return;
      final source = counts['source'];
      final counters = counts['counters'];
      if (source is! String || counters is! Map) return;
      for (final entry in counters.entries) {
        if (!mounted) return;
        final values = entry.value;
        if (entry.key is String && values is List && values.length == 2) {
          final id = entry.key as String;
          if (!_state.counters.any((counter) => counter.id == id)) {
            final project = _state.projects
                .where((item) => _widgetCounterId(item) == id)
                .firstOrNull;
            if (project != null) await _ensureProjectCounter(project);
            if (!mounted) return;
          }
          await _state.applyWidgetCounts(
            id,
            source,
            values[0] as int,
            values[1] as int,
          );
        }
      }
    });
    return _widgetSync;
  }

  void _queueWidgetLaunch(String? projectId, String? counterId) {
    _pendingWidgetLaunch = (projectId: projectId, counterId: counterId);
    if (_state.isLoaded) _consumeWidgetLaunch();
  }

  void _consumeWidgetLaunch() {
    final launch = _pendingWidgetLaunch;
    if (!mounted || launch == null || _settingsOpen) return;
    _pendingWidgetLaunch = null;
    final project = _findProject(launch.projectId);
    final counter = _state.counters
        .where((item) => item.id == launch.counterId)
        .firstOrNull;

    Navigator.of(context).popUntil((route) => route.isFirst);
    if (counter == null && project != null) {
      unawaited(_openProjectCounter(project));
      return;
    }
    setState(() {
      _tab = counter == null ? 2 : 1;
      if (counter != null) _selectedCounterId = counter.id;
    });
  }

  CrochetProject? _findProject(String? id) =>
      _state.projects.where((project) => project.id == id).firstOrNull;

  String _widgetCounterId(CrochetProject project) => 'project-${project.id}';

  CrochetCounter? _counterForProject(String projectId) =>
      _state.counters.where((item) => item.projectId == projectId).firstOrNull;

  void _updateProjectWidget({String? selectCounterId}) {
    if (!supportsAndroidServices) return;
    final secondsByProject = <String?, int>{};
    for (final session in _state.sessions) {
      secondsByProject.update(
        session.projectId,
        (seconds) => seconds + session.durationSeconds,
        ifAbsent: () => session.durationSeconds,
      );
    }
    final running = _state.activeSession;
    WidgetProject entry(CrochetCounter counter, CrochetProject? project) => (
      projectId: project?.id,
      counterId: counter.id,
      name: project == null || counter.name == project.name
          ? counter.name
          : '${project.name} · ${counter.name}',
      stitches: counter.stitches,
      rows: counter.rows,
      seconds:
          (secondsByProject[project?.id] ?? 0) +
          (project == null ? _state.elapsedSeconds : 0),
      runningSince: counter.projectId == running?.projectId
          ? running?.resumedAt?.millisecondsSinceEpoch
          : null,
      widgetSource: counter.widgetSource,
      widgetStitches: counter.widgetStitches,
      widgetRows: counter.widgetRows,
    );
    final projectsById = {
      for (final project in _state.projects) project.id: project,
    };
    final counters = _state.counters;
    final linkedProjects = {for (final counter in counters) counter.projectId};
    unawaited(
      _projectWidget.update([
        for (final counter in counters)
          if (counter.projectId == null) entry(counter, null),
        for (final counter in counters)
          if (projectsById.containsKey(counter.projectId))
            entry(counter, projectsById[counter.projectId]),
        for (final project in _state.projects)
          if (!linkedProjects.contains(project.id))
            entry(
              CrochetCounter(
                id: _widgetCounterId(project),
                name: project.name,
                projectId: project.id,
              ),
              project,
            ),
      ], selectCounterId: selectCounterId),
    );
  }

  void _selectCounter(String id) {
    setState(() => _selectedCounterId = id);
    _updateProjectWidget();
  }

  Future<CrochetCounter> _ensureProjectCounter(CrochetProject project) async {
    final existing = _counterForProject(project.id);
    if (existing != null) return existing;
    final counter = CrochetCounter(
      id: _widgetCounterId(project),
      name: project.name,
      projectId: project.id,
    );
    await _state.addCounter(counter);
    return counter;
  }

  Future<void> _openProjectCounter(CrochetProject project) async {
    await _syncWidgetCounts();
    if (!mounted) return;
    final counter = await _ensureProjectCounter(project);
    if (!mounted) return;
    setState(() {
      _selectedCounterId = counter.id;
      _tab = 1;
    });
  }

  Future<void> _setWidgetProject(CrochetProject project) async {
    await _syncWidgetCounts();
    if (!mounted) return;
    final counter = await _ensureProjectCounter(project);
    if (!mounted) return;
    _updateProjectWidget(selectCounterId: counter.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${project.name} selecionado para o widget.')),
    );
  }

  Future<void> _openReference(String reference) async {
    if (isRemoteAttachment(reference) &&
        safeCrochetWebReference(reference) == null) {
      return;
    }
    var opened = false;
    try {
      opened = !kIsWeb && isRemoteAttachment(reference)
          ? await _projectWidget.openVideo(reference)
          : await _attachments.openReference(reference);
    } on Exception {
      // The browser may deny local file access, or the attachment was removed.
    } on StateError {
      // IndexedDB can be unavailable in restricted browsing contexts.
    }
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir a referência.')),
    );
  }

  void _openProjectDetails(CrochetProject original) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) => AnimatedBuilder(
          animation: _state,
          builder: (_, _) {
            final project = _findProject(original.id);
            if (project == null) {
              return const CrochetDetailsUnavailable(label: 'Projeto');
            }
            final recipe = _state.recipes
                .where((item) => item.id == project.recipeId)
                .firstOrNull;
            return CrochetProjectDetails(
              project: project,
              recipe: recipe,
              store: _attachments,
              onEdit: () => _editProject(project),
              onCounter: () {
                Navigator.of(routeContext).pop();
                unawaited(_openProjectCounter(project));
              },
              onRecipe: recipe == null
                  ? null
                  : () => _openRecipeDetails(recipe),
              onReference: _openReference,
            );
          },
        ),
      ),
    );
  }

  void _openRecipeDetails(CrochetRecipe original) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AnimatedBuilder(
          animation: _state,
          builder: (_, _) {
            final recipe = _state.recipes
                .where((item) => item.id == original.id)
                .firstOrNull;
            if (recipe == null) {
              return const CrochetDetailsUnavailable(label: 'Receita');
            }
            return CrochetRecipeDetails(
              recipe: recipe,
              store: _attachments,
              onEdit: () => _editRecipe(recipe),
              onReference: _openReference,
            );
          },
        ),
      ),
    );
  }

  Future<void> _checkForUpdates() async {
    final update = await AppUpdater().checkSilently();
    if (!mounted || update == null) return;
    await _showAvailableUpdateDialog(update);
  }

  Future<void> _showAvailableUpdateDialog(ReleaseUpdate update) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(dialogContext).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.system_update_alt_rounded,
                color: Theme.of(dialogContext).colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Uma novidade chegou!',
                    style: TextStyle(
                      fontFamily: 'Quicksand',
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    'Miau Crochê · versão ${update.version}',
                    style: TextStyle(
                      color: Theme.of(
                        dialogContext,
                      ).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(
                    dialogContext,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: Theme.of(dialogContext).colorScheme.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 7),
                        const Text(
                          'O que mudou',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ..._releaseNoteWidgets(dialogContext, update.notes),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'A atualização será baixada no aplicativo. O Android pedirá sua confirmação para instalar.',
                style: TextStyle(
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Depois'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              unawaited(_openSettings());
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Ver atualização'),
          ),
        ],
      ),
    );
  }

  List<Widget> _releaseNoteWidgets(BuildContext dialogContext, String notes) {
    final lines = notes
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .where((line) => !line.toLowerCase().contains('full changelog'))
        .where((line) => !line.startsWith('http'))
        .toList();
    if (lines.isEmpty) {
      return [
        const Text('Esta versão traz melhorias e ajustes para o Miau Crochê.'),
      ];
    }

    return lines.map((line) {
      final isBullet = line.startsWith('- ') || line.startsWith('* ');
      final isHeading = line.startsWith('#');
      final clean = line
          .replaceFirst(RegExp(r'^#{1,4}\s*'), '')
          .replaceFirst(RegExp(r'^[-*]\s*'), '')
          .trim();
      if (clean.isEmpty) return const SizedBox.shrink();
      if (isHeading) {
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 5),
          child: Text(
            clean,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        );
      }
      if (isBullet) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: Theme.of(dialogContext).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  clean,
                  style: const TextStyle(height: 1.35, fontSize: 13),
                ),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(clean, style: const TextStyle(height: 1.35, fontSize: 13)),
      );
    }).toList();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
      if (_state.isLoaded) {
        _updateProjectWidget();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _counterWakeLock.dispose();
    _cloudDebounce?.cancel();
    _projectWidget.dispose();
    _state
      ..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  static const _desktopNavMinWidth = 1050.0;
  static const _destinations = [
    (label: 'Início', icon: Icons.pets_outlined, selected: Icons.pets_rounded),
    (
      label: 'Contador',
      icon: Icons.add_circle_outline_rounded,
      selected: Icons.add_circle_rounded,
    ),
    (
      label: 'Projetos',
      icon: Icons.work_outline_rounded,
      selected: Icons.work_rounded,
    ),
    (
      label: 'Histórico',
      icon: Icons.history_toggle_off_rounded,
      selected: Icons.history_rounded,
    ),
    (
      label: 'Receitas',
      icon: Icons.menu_book_outlined,
      selected: Icons.menu_book_rounded,
    ),
  ];

  void _selectTab(int index) => setState(() => _tab = index);

  @override
  Widget build(BuildContext context) {
    // Subscribe to current route changes, including dialogs covering Counter.
    _counterRouteCurrent = ModalRoute.isCurrentOf(context) ?? false;
    _syncCounterWakeLock();
    if (!kIsWeb) return CenteredAppPage(child: _buildScaffold(context));
    return LayoutBuilder(
      builder: (context, constraints) {
        final sidebar = constraints.maxWidth >= _desktopNavMinWidth;
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Row(
            children: [
              if (sidebar)
                NavigationRail(
                  extended: true,
                  minExtendedWidth: 184,
                  groupAlignment: -1,
                  scrollable: true,
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    for (final destination in _destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selected),
                        label: Text(destination.label),
                      ),
                  ],
                ),
              if (sidebar) const VerticalDivider(width: 1),
              Expanded(
                // Keep the same scaffold and IndexedStack during resize.
                key: const ValueKey('croche-workspace'),
                child: CenteredAppPage(
                  child: _buildScaffold(context, sidebar: sidebar),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScaffold(BuildContext context, {bool sidebar = false}) {
    final selectedCounterId = _selectedCounter?.id ?? '';
    final counterProject = _findProject(_selectedCounter?.projectId);
    final counterRecipe = _state.recipes
        .where((recipe) => recipe.id == counterProject?.recipeId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Configurações',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
                IconButton(
                  tooltip: 'Backup e transferência',
                  onPressed: _manageBackup,
                  icon: const Icon(Icons.backup_outlined),
                ),
              ],
            ),
          ),
        ],
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.pets_rounded,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _destinations[_tab].label,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      body: !_state.isLoaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tab,
              children: [
                HomeScreen(
                  stitches: _state.stitches,
                  rows: _state.rows,
                  timeLabel: _state.formatDuration(_state.totalTrackedSeconds),
                  projectCount: _state.projects.length,
                  recipeCount: _state.recipes.length,
                  activeProjectName:
                      counterProject?.name ??
                      _state.projects
                          .where((p) => p.status == 'Em andamento')
                          .firstOrNull
                          ?.name,
                  hasActiveSession: _state.activeSession != null,
                  isRunning: _state.isRunning,
                  onOpenCounter: () => setState(() => _tab = 1),
                  onOpenProjects: () => setState(() => _tab = 2),
                  onOpenRecipes: () => setState(() => _tab = 4),
                ),
                CounterScreen(
                  counters: _state.counters,
                  selectedCounterId: selectedCounterId,
                  projects: _state.projects,
                  timeLabel: _state.timeLabel,
                  isRunning: _state.isRunning,
                  hasActiveSession: _state.activeSession != null,
                  maximumMinutes: _state.sessionMaximumMinutes,
                  onSetMaximumMinutes: _state.setSessionMaximum,
                  onFinishTimer: _state.finishSession,
                  onResetTimer: _state.resetSession,
                  onSelectCounter: _selectCounter,
                  onAddCounter: _createCounter,
                  soundEnabled: _counterSound,
                  onToggleSound: _toggleCounterSound,
                  onIncrementStitch: () async {
                    final crossed = await _adjustCounterWithClick(
                      selectedCounterId,
                      true,
                      1,
                    );
                    return mounted &&
                        _tab == 1 &&
                        crossed &&
                        _selectedCounter?.id == selectedCounterId;
                  },
                  onDecrementStitch: () =>
                      _adjustCounterWithClick(selectedCounterId, true, -1),
                  onIncrementRow: () async {
                    final crossed = await _adjustCounterWithClick(
                      selectedCounterId,
                      false,
                      1,
                    );
                    return mounted &&
                        _tab == 1 &&
                        crossed &&
                        _selectedCounter?.id == selectedCounterId;
                  },
                  onDecrementRow: () =>
                      _adjustCounterWithClick(selectedCounterId, false, -1),
                  onUpdateGoal: _state.updateCounterGoal,
                  onResetMeasure: _state.resetCounterMeasure,
                  onUndoStitch:
                      _state.canUndoCounterMeasure(selectedCounterId, true)
                      ? () => _undoCounterWithClick(selectedCounterId, true)
                      : null,
                  onUndoRow:
                      _state.canUndoCounterMeasure(selectedCounterId, false)
                      ? () => _undoCounterWithClick(selectedCounterId, false)
                      : null,
                  projectReferenceLabel: counterRecipe != null
                      ? 'Ver receita'
                      : counterProject != null
                      ? 'Ver projeto'
                      : null,
                  onOpenProjectReference: counterRecipe != null
                      ? () => _openRecipeDetails(counterRecipe)
                      : counterProject != null
                      ? () => _openProjectDetails(counterProject)
                      : null,
                  onToggleTimer: () => _state.toggleTimer(
                    projectId: _state.counters
                        .firstWhere((item) => item.id == selectedCounterId)
                        .projectId,
                  ),
                  onReset: () => _state.resetCounter(selectedCounterId),
                ),
                ProjectsScreen(
                  projects: _state.projects,
                  recipes: _state.recipes,
                  onAdd: () => _editProject(),
                  onOpen: _openProjectDetails,
                  onEdit: _editProject,
                  onCounter: _openProjectCounter,
                  onWidget: supportsAndroidServices ? _setWidgetProject : null,
                  onReference: _openReference,
                  onDelete: (id) => _confirmDelete(
                    title: 'Excluir projeto?',
                    message: 'O projeto será removido permanentemente.',
                    onConfirm: () => _state.removeProject(id),
                  ),
                ),
                HistoryScreen(
                  projects: _state.projects,
                  sessions: _state.sessions,
                  activeSession: _state.activeSession,
                  totalSeconds: _state.totalTrackedSeconds,
                  formatDuration: _state.formatDuration,
                  onStart: (projectId) =>
                      _state.startSession(projectId: projectId),
                  onPause: _state.pauseSession,
                  onResume: _state.resumeSession,
                  onFinish: _state.finishSession,
                  onDelete: (id) => _confirmDelete(
                    title: 'Excluir sessão?',
                    message:
                        'O tempo dessa sessão será removido do histórico e dos totais.',
                    onConfirm: () => _state.removeSession(id),
                  ),
                ),
                RecipesScreen(
                  recipes: _state.recipes,
                  onAdd: () => _editRecipe(),
                  onOpen: _openRecipeDetails,
                  onEdit: _editRecipe,
                  onDelete: (id) => _confirmDelete(
                    title: 'Excluir receita?',
                    message: 'Projetos vinculados perderão essa associação.',
                    onConfirm: () => _state.removeRecipe(id),
                  ),
                  onFavorite: _state.toggleRecipeFavorite,
                ),
              ],
            ),
      bottomNavigationBar: sidebar
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final destination in _destinations)
                  NavigationDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selected),
                    label: destination.label,
                  ),
              ],
            ),
    );
  }

  Future<void> _openSettings() async {
    if (cloudOperationBusy) return;
    _settingsOpen = true;
    final routeBusy = ValueNotifier<bool>(false);
    _cloudDebounce?.cancel();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CloudNavigationGuard(
            busy: routeBusy,
            child: AppSettingsScreen(
              cloudPanel: CloudPanel(
                state: _state,
                readWidgets: _syncWidgetCounts,
                onBusyChanged: (value) {
                  if (_settingsOpen) routeBusy.value = value;
                },
              ),
            ),
          ),
        ),
      );
    } finally {
      _settingsOpen = false;
      // The route may still be animating out; its guard owns no pending I/O
      // once navigation is allowed.
      if (mounted) {
        await _syncWidgetCounts();
        if (mounted) {
          _consumeWidgetLaunch();
          _scheduleCloudBackup();
        }
      }
    }
  }

  Future<void> _manageBackup() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Backup e transferência',
                style: TextStyle(
                  fontFamily: 'Quicksand',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Exporte seus dados para guardar ou transferir para outro celular.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _exportBackup();
                },
                icon: const Icon(Icons.file_upload_outlined),
                label: const Text('Exportar backup'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _importBackup();
                },
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Importar backup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportBackup() async {
    try {
      await _syncWidgetCounts();
      final data = _state.createBackupSnapshot();
      final imagePaths = <String>{
        for (final project in data.projects) ...project.imagePaths,
        for (final project in data.projects)
          if (project.pdfPath != null) project.pdfPath!,
        for (final recipe in data.recipes) ...recipe.imagePaths,
      };
      final images = <String, List<int>>{};
      for (final path in imagePaths) {
        if (isRemoteAttachment(path)) continue;
        try {
          final bytes = await _attachments.read(path);
          if (bytes != null) images[path] = bytes;
        } on UnmanagedAttachment {
          // Old paths from another device are metadata, not readable files.
        }
      }
      final backup = CrochetBackup(
        data: data,
        createdAt: DateTime.now(),
        images: images,
      );
      final bytes = Uint8List.fromList(utf8.encode(backup.encode()));
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Salvar backup do Miau Crochê',
        mimeType: 'application/json',
        fileName:
            'miau-croche-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json',
        bytes: bytes,
      );
      if (!mounted || (!kIsWeb && saved == null)) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Backup exportado com ${data.projects.length} projetos, ${data.recipes.length} receitas e ${images.length} imagens.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao exportar backup: $error')),
        );
      }
    }
  }

  Future<void> _importBackup() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Selecionar backup do Miau Crochê',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null || !mounted) {
        return;
      }
      final backupBytes = await picked.readAsBytes();
      if (!mounted) {
        return;
      }
      final backup = CrochetBackup.decode(utf8.decode(backupBytes));
      final data = backup.data;
      final mode = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Conferir backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Criado em: ${backup.createdAt.toLocal()}'),
              const SizedBox(height: 12),
              Text('• ${data.projects.length} projetos'),
              Text('• ${data.recipes.length} receitas'),
              Text('• ${data.counters.length} contadores'),
              Text('• ${data.sessions.length} sessões no histórico'),
              Text('• ${backup.imageCount} imagens incluídas'),
              const SizedBox(height: 12),
              const Text(
                'Substituir apaga os dados atuais. Mesclar mantém os registros existentes e atualiza os que tiverem o mesmo identificador.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Mesclar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Substituir tudo'),
            ),
          ],
        ),
      );
      if (mode == null || !mounted) {
        return;
      }

      final restoredPaths = <String, String>{};
      for (final entry in backup.images.entries) {
        // Never use the imported path as a filesystem destination.
        restoredPaths[entry.key] = await _attachments.write(
          entry.value,
          entry.key,
        );
      }
      if (!mounted) return;
      String remap(String path) => restoredPaths[path] ?? path;
      final restoredData = CrochetAppData(
        stitches: data.stitches,
        rows: data.rows,
        elapsedSeconds: data.elapsedSeconds,
        projects: data.projects
            .map(
              (item) => CrochetProject(
                id: item.id,
                name: item.name,
                createdAt: item.createdAt,
                description: item.description,
                recipeId: item.recipeId,
                status: item.status,
                startedAt: item.startedAt,
                targetDate: item.targetDate,
                completedAt: item.completedAt,
                imagePaths: item.imagePaths.map(remap).toList(),
                pdfPath: item.pdfPath == null ? null : remap(item.pdfPath!),
                videoUrl: item.videoUrl,
              ),
            )
            .toList(),
        recipes: data.recipes
            .map(
              (item) => CrochetRecipe(
                id: item.id,
                title: item.title,
                description: item.description,
                materials: item.materials,
                yarn: item.yarn,
                yarnQuantity: item.yarnQuantity,
                hook: item.hook,
                gauge: item.gauge,
                instructions: item.instructions,
                imagePaths: item.imagePaths.map(remap).toList(),
                isFavorite: item.isFavorite,
              ),
            )
            .toList(),
        counters: data.counters,
        sessions: data.sessions,
      );
      await _state.restoreBackup(restoredData, merge: mode);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              mode
                  ? 'Backup mesclado com sucesso.'
                  : 'Backup restaurado com sucesso.',
            ),
          ),
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Backup inválido ou incompatível: ${error.message}'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Falha ao importar backup. Os dados atuais foram preservados: $error',
            ),
          ),
        );
      }
    }
  }

  Future<void> _createCounter() async {
    final name = TextEditingController();
    final targetStitches = TextEditingController();
    final targetRows = TextEditingController();
    String? projectId;
    final formKey = GlobalKey<FormState>();
    final saved = await _showDetailsEditor(
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Novo contador'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Nome da etapa ou peça *',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Informe um nome.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      value: projectId,
                      decoration: const InputDecoration(labelText: 'Projeto'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Sem projeto'),
                        ),
                        ..._state.projects.map(
                          (project) => DropdownMenuItem<String?>(
                            value: project.id,
                            child: Text(project.name),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => projectId = value),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: targetStitches,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Meta de pontos (opcional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: targetRows,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Meta de carreiras (opcional)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Criar contador'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      final counter = CrochetCounter(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        projectId: projectId,
        targetStitches: int.tryParse(targetStitches.text),
        targetRows: int.tryParse(targetRows.text),
      );
      await _state.addCounter(counter);
      if (mounted) _selectCounter(counter.id);
    }
    name.dispose();
    targetStitches.dispose();
    targetRows.dispose();
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
    }
  }

  Future<void> _pickPhoto(
    TextEditingController controller,
    StateSetter updateDialog,
    BuildContext dialogContext,
  ) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) {
        return;
      }
      if (!dialogContext.mounted) return;
      final destination = await _attachments.write(
        await picked.readAsBytes(),
        picked.name,
      );
      if (!dialogContext.mounted) return;
      final references = _lines(controller.text)..add(destination);
      controller.text = references.join('\n');
      updateDialog(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível adicionar a foto: $error')),
        );
      }
    }
  }

  Future<bool?> _showDetailsEditor({required WidgetBuilder builder}) async {
    final route = DialogRoute<bool>(context: context, builder: builder);
    final result = await Navigator.of(context, rootNavigator: true).push(route);
    // The form still uses its text controllers during the exit animation.
    await route.completed;
    return result;
  }

  Future<void> _editProject([CrochetProject? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    final images = TextEditingController(
      text: existing?.imagePaths.join('\n') ?? '',
    );
    final video = TextEditingController(text: existing?.videoUrl ?? '');
    var pdfPath = existing?.pdfPath;
    var status = existing?.status ?? 'Em andamento';
    var recipeId = existing?.recipeId;
    var startedAt = existing?.startedAt;
    var targetDate = existing?.targetDate;
    final formKey = GlobalKey<FormState>();

    final result = await _showDetailsEditor(
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Novo projeto' : 'Editar projeto'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nome do projeto *',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Informe um nome.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: description,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Descrição'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: video,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Link do vídeo',
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) return null;
                        final uri = Uri.tryParse(text);
                        return uri != null &&
                                uri.host.isNotEmpty &&
                                (uri.scheme == 'https' || uri.scheme == 'http')
                            ? null
                            : 'Informe um link HTTP ou HTTPS.';
                      },
                    ),
                    if (pdfPath != null)
                      ListTile(
                        title: const Text(kIsWeb ? 'Baixar PDF' : 'Abrir PDF'),
                        onTap: () => _openReference(pdfPath!),
                        trailing: IconButton(
                          tooltip: 'Remover PDF',
                          icon: const Icon(Icons.close),
                          onPressed: () => setDialogState(() => pdfPath = null),
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(
                        pdfPath == null ? 'Anexar PDF' : 'Trocar PDF',
                      ),
                      onPressed: () async {
                        try {
                          final picked = await FilePicker.pickFile(
                            type: FileType.custom,
                            allowedExtensions: ['pdf'],
                          );
                          if (picked == null || !context.mounted) return;
                          final destination = await _attachments.write(
                            await picked.readAsBytes(),
                            'receita.pdf',
                          );
                          if (context.mounted) {
                            setDialogState(() => pdfPath = destination);
                          }
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Não foi possível anexar o PDF: $error',
                                ),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items:
                          const [
                                'Não iniciado',
                                'Em andamento',
                                'Pausado',
                                'Concluído',
                              ]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ),
                              )
                              .toList(),
                      onChanged: (value) =>
                          setDialogState(() => status = value ?? status),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      value: recipeId,
                      decoration: const InputDecoration(
                        labelText: 'Receita vinculada',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Sem receita'),
                        ),
                        ..._state.recipes.map(
                          (recipe) => DropdownMenuItem<String?>(
                            value: recipe.id,
                            child: Text(
                              recipe.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => recipeId = value),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              startedAt == null
                                  ? 'Data de início'
                                  : 'Início: ${_dateLabel(startedAt!)}',
                            ),
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: startedAt ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setDialogState(() => startedAt = date);
                              }
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.event_outlined),
                            label: Text(
                              targetDate == null
                                  ? 'Prazo'
                                  : 'Prazo: ${_dateLabel(targetDate!)}',
                            ),
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: targetDate ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setDialogState(() => targetDate = date);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _pickPhoto(images, setDialogState, context),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Adicionar foto da galeria'),
                      ),
                    ),
                    TextFormField(
                      controller: images,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Fotos adicionadas (ou URLs)',
                        helperText:
                            'Uma referência por linha. Fotos da galeria ficam salvas no app.',
                        prefixIcon: Icon(Icons.photo_library_outlined),
                      ),
                    ),
                    if (kIsWeb)
                      WebAttachmentGallery(
                        controller: images,
                        store: _attachments,
                        onReference: _openReference,
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      final now = DateTime.now();
      await _state.saveProject(
        CrochetProject(
          id: existing?.id ?? now.microsecondsSinceEpoch.toString(),
          name: name.text.trim(),
          createdAt: existing?.createdAt ?? now,
          description: description.text.trim(),
          recipeId: recipeId,
          status: status,
          startedAt: startedAt,
          targetDate: targetDate,
          completedAt: status == 'Concluído'
              ? (existing?.completedAt ?? now)
              : null,
          imagePaths: _lines(images.text),
          videoUrl: video.text.trim().isEmpty ? null : video.text.trim(),
          pdfPath: pdfPath,
        ),
      );
    }
    name.dispose();
    description.dispose();
    images.dispose();
    video.dispose();
  }

  Future<void> _editRecipe([CrochetRecipe? existing]) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    final materials = TextEditingController(
      text: existing?.materials.join('\n') ?? '',
    );
    final yarn = TextEditingController(text: existing?.yarn ?? '');
    final yarnQuantity = TextEditingController(
      text: existing?.yarnQuantity ?? '',
    );
    final hook = TextEditingController(text: existing?.hook ?? '');
    final gauge = TextEditingController(text: existing?.gauge ?? '');
    final instructions = TextEditingController(
      text: existing?.instructions.join('\n') ?? '',
    );
    final images = TextEditingController(
      text: existing?.imagePaths.join('\n') ?? '',
    );
    var favorite = existing?.isFavorite ?? false;
    final formKey = GlobalKey<FormState>();

    final result = await _showDetailsEditor(
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Nova receita' : 'Editar receita'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Título da receita *',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Informe um título.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: description,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Descrição'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: materials,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Materiais',
                        helperText: 'Um material por linha.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: yarn,
                      decoration: const InputDecoration(
                        labelText: 'Tipo / nome do fio',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: yarnQuantity,
                      decoration: const InputDecoration(
                        labelText:
                            'Quantidade de fio (ex.: 2 novelos de 100 g)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: hook,
                      decoration: const InputDecoration(
                        labelText: 'Agulha (ex.: 4 mm)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: gauge,
                      decoration: const InputDecoration(
                        labelText:
                            'Amostra / tensão (ex.: 10 x 10 cm = 18 pb x 20 carr.)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: instructions,
                      minLines: 4,
                      maxLines: 10,
                      decoration: const InputDecoration(
                        labelText: 'Instruções por etapas',
                        helperText: 'Uma etapa por linha.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _pickPhoto(images, setDialogState, context),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Adicionar imagem da galeria'),
                      ),
                    ),
                    TextFormField(
                      controller: images,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Imagens adicionadas (ou URLs)',
                        helperText:
                            'Uma referência por linha. Imagens da galeria ficam salvas no app.',
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: favorite,
                      title: const Text('Adicionar aos favoritos'),
                      onChanged: (value) =>
                          setDialogState(() => favorite = value ?? false),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Salvar receita'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      await _state.saveRecipe(
        CrochetRecipe(
          id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
          title: title.text.trim(),
          description: description.text.trim(),
          materials: _lines(materials.text),
          yarn: yarn.text.trim(),
          yarnQuantity: yarnQuantity.text.trim(),
          hook: hook.text.trim(),
          gauge: gauge.text.trim(),
          instructions: _lines(instructions.text),
          imagePaths: _lines(images.text),
          isFavorite: favorite,
        ),
      );
    }
    for (final controller in [
      title,
      description,
      materials,
      yarn,
      yarnQuantity,
      hook,
      gauge,
      instructions,
      images,
    ]) {
      controller.dispose();
    }
  }
}

List<String> _lines(String value) => value
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .toList();

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
