import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/crochet_repository.dart';
import '../domain/models.dart';
import 'app_state.dart';
import 'widgets.dart';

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
  void initState() { super.initState(); _state = CrochetAppState(widget.repository)..addListener(_refresh); _state.load(); }
  void _refresh() { if (mounted) setState(() {}); }
  @override
  void dispose() { _state..removeListener(_refresh)..dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    const titles = ['Início', 'Contador', 'Projetos', 'Receitas'];
    return Scaffold(
      appBar: AppBar(title: Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: AppColors.palePink, borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.pets_rounded, color: AppColors.pink)), const SizedBox(width: 10), Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800))])),
      body: !_state.isLoaded ? const Center(child: CircularProgressIndicator()) : IndexedStack(index: _tab, children: [_home(), _counter(), _collection(projects: true), _collection(projects: false)]),
      bottomNavigationBar: NavigationBar(selectedIndex: _tab, onDestinationSelected: (v) => setState(() => _tab = v), destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Início'),
        NavigationDestination(icon: Icon(Icons.plus_one_rounded), label: 'Contador'),
        NavigationDestination(icon: Icon(Icons.work_outline_rounded), label: 'Projetos'),
        NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Receitas'),
      ]),
    );
  }

  Widget _home() => ListView(padding: const EdgeInsets.all(20), children: [
        Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE6EF), Color(0xFFFFF3F7)]), borderRadius: BorderRadius.circular(26)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Um ponto de cada vez.', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.ink)), const SizedBox(height: 6), const Text('Seu cantinho para organizar e acompanhar o crochê.', style: TextStyle(color: AppColors.ink)), const SizedBox(height: 18),
          FilledButton.icon(onPressed: () => setState(() => _tab = 1), icon: const Icon(Icons.add), label: const Text('Abrir contador'), style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white)),
        ])), const SizedBox(height: 18), Row(children: [Expanded(child: StatCard(title: 'Pontos', value: '${_state.stitches}', icon: Icons.grid_4x4_rounded)), const SizedBox(width: 12), Expanded(child: StatCard(title: 'Carreiras', value: '${_state.rows}', icon: Icons.layers_outlined))]), const SizedBox(height: 12),
        StatCard(title: 'Tempo nesta sessão', value: _state.timeLabel, icon: Icons.timer_outlined), const SizedBox(height: 20), const Text('Seu espaço de criação', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)), const SizedBox(height: 10),
        _quickLink(Icons.work_outline_rounded, 'Projetos', '${_state.projects.length} cadastrados', 2), _quickLink(Icons.menu_book_outlined, 'Receitas', '${_state.recipes.length} salvas', 3),
      ]);

  Widget _quickLink(IconData icon, String title, String subtitle, int tab) => Card(child: ListTile(leading: Icon(icon, color: AppColors.pink), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: () => setState(() => _tab = tab)));

  Widget _counter() => ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Contador de crochê', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)), const SizedBox(height: 6), const Text('Toque no botão grande a cada ponto ou carreira.', style: TextStyle(color: Colors.black54)), const SizedBox(height: 20),
        CounterCard(title: 'Pontos', value: _state.stitches, icon: Icons.grid_4x4_rounded, onIncrement: () => _state.changeCounters(stitchesDelta: 1), onDecrement: () => _state.changeCounters(stitchesDelta: -1)), const SizedBox(height: 14),
        CounterCard(title: 'Carreiras', value: _state.rows, icon: Icons.layers_outlined, onIncrement: () => _state.changeCounters(rowsDelta: 1), onDecrement: () => _state.changeCounters(rowsDelta: -1)), const SizedBox(height: 18),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Cronômetro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), const SizedBox(height: 10), Center(child: Text(_state.timeLabel, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800))), const SizedBox(height: 12), SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _state.toggleTimer, icon: Icon(_state.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded), label: Text(_state.isRunning ? 'Pausar' : 'Iniciar'), style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white)))]))),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _state.resetCounters, icon: const Icon(Icons.restart_alt), label: const Text('Zerar pontos e carreiras'))),
      ]);

  Widget _collection({required bool projects}) {
    final projectItems = _state.projects;
    final recipeItems = _state.recipes;
    final title = projects ? 'Seus projetos' : 'Receitas';
    final subtitle = projects ? 'Acompanhe cada peça do começo ao acabamento.' : 'Guarde suas receitas e instruções favoritas.';
    final icon = projects ? Icons.shopping_bag_outlined : Icons.menu_book_outlined;
    final items = projects ? projectItems.map((e) => (id: e.id, label: e.name)).toList() : recipeItems.map((e) => (id: e.id, label: e.title)).toList();
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)), const SizedBox(height: 6), Text(subtitle, style: const TextStyle(color: Colors.black54)), const SizedBox(height: 18),
      FilledButton.icon(onPressed: () => _addItem(projects), icon: const Icon(Icons.add), label: const Text('Adicionar'), style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white)), const SizedBox(height: 12),
      if (items.isEmpty) Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 20), child: Column(children: [Icon(icon, size: 38, color: AppColors.pink), const SizedBox(height: 10), const Text('Ainda não há itens por aqui.', style: TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), const Text('Use o botão acima para adicionar o primeiro.', style: TextStyle(color: Colors.black54), textAlign: TextAlign.center)])))
      else ...items.map((item) => Card(child: ListTile(leading: CircleAvatar(backgroundColor: AppColors.palePink, child: Icon(icon, color: AppColors.pink)), title: Text(item.label, style: const TextStyle(fontWeight: FontWeight.w700)), trailing: IconButton(tooltip: 'Excluir', icon: const Icon(Icons.delete_outline), onPressed: () => projects ? _state.removeProject(item.id) : _state.removeRecipe(item.id))))),
    ]);
  }

  Future<void> _addItem(bool projects) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(projects ? 'Novo projeto' : 'Nova receita'),
      content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Digite um nome'), onSubmitted: (text) => Navigator.pop(dialogContext, text.trim())),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Salvar'))],
    ));
    controller.dispose();
    if (value == null || value.isEmpty) return;
    if (projects) { await _state.addProject(value); } else { await _state.addRecipe(value); }
  }
}
