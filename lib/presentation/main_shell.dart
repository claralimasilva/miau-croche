// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/crochet_repository.dart';
import 'app_state.dart';
import 'screens/collection_screen.dart';
import 'screens/counter_screen.dart';
import 'screens/home_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({required this.repository, super.key});
  final CrochetRepository repository;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final CrochetAppState _state;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _state = CrochetAppState(widget.repository)..addListener(_refresh);
    _state.load();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state
      ..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Início', 'Contador', 'Projetos', 'Receitas'];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.palePink,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.pets_rounded, color: AppColors.pink),
            ),
            const SizedBox(width: 10),
            Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800)),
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
                  timeLabel: _state.timeLabel,
                  projectCount: _state.projects.length,
                  recipeCount: _state.recipes.length,
                  onOpenCounter: () => setState(() => _tab = 1),
                  onOpenProjects: () => setState(() => _tab = 2),
                  onOpenRecipes: () => setState(() => _tab = 3),
                ),
                CounterScreen(
                  stitches: _state.stitches,
                  rows: _state.rows,
                  timeLabel: _state.timeLabel,
                  isRunning: _state.isRunning,
                  onIncrementStitch: () => _state.changeCounters(stitchesDelta: 1),
                  onDecrementStitch: () => _state.changeCounters(stitchesDelta: -1),
                  onIncrementRow: () => _state.changeCounters(rowsDelta: 1),
                  onDecrementRow: () => _state.changeCounters(rowsDelta: -1),
                  onToggleTimer: _state.toggleTimer,
                  onReset: _state.resetCounters,
                ),
                CollectionScreen(
                  title: 'Seus projetos',
                  subtitle: 'Acompanhe cada peça do começo ao acabamento.',
                  icon: Icons.shopping_bag_outlined,
                  items: _state.projects
                      .map((e) => CollectionItem(id: e.id, label: e.name))
                      .toList(),
                  onAdd: () => _addItem(projects: true),
                  onDelete: _state.removeProject,
                ),
                CollectionScreen(
                  title: 'Receitas',
                  subtitle: 'Guarde suas receitas e instruções favoritas.',
                  icon: Icons.menu_book_outlined,
                  items: _state.recipes
                      .map((e) => CollectionItem(id: e.id, label: e.title))
                      .toList(),
                  onAdd: () => _addItem(projects: false),
                  onDelete: _state.removeRecipe,
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.plus_one_rounded),
            label: 'Contador',
          ),
          NavigationDestination(
            icon: Icon(Icons.work_outline_rounded),
            label: 'Projetos',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: 'Receitas',
          ),
        ],
      ),
    );
  }

  Future<void> _addItem({required bool projects}) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(projects ? 'Novo projeto' : 'Nova receita'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Digite um nome'),
          onSubmitted: (text) => Navigator.pop(dialogContext, text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || value == null || value.isEmpty) return;
    if (projects) {
      await _state.addProject(value);
    } else {
      await _state.addRecipe(value);
    }
  }
}
