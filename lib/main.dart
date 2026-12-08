// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiauCrocheApp());
}

const _pink = Color(0xFFE98EAE);
const _palePink = Color(0xFFFFEEF4);
const _ink = Color(0xFF493B43);

class MiauCrocheApp extends StatelessWidget {
  const MiauCrocheApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Miau Crochê',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _pink,
          surface: const Color(0xFFFFFAFC),
        ),
        scaffoldBackgroundColor: const Color(0xFFFFFAFC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFFFAFC),
          foregroundColor: _ink,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xFFF4DCE5)),
          ),
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  int _stitches = 0;
  int _rows = 0;
  int _seconds = 0;
  bool _running = false;
  Timer? _ticker;
  List<String> _projects = [];
  List<String> _recipes = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _stitches = prefs.getInt('stitches') ?? 0;
      _rows = prefs.getInt('rows') ?? 0;
      _seconds = prefs.getInt('seconds') ?? 0;
      _projects = prefs.getStringList('projects') ?? [];
      _recipes = prefs.getStringList('recipes') ?? [];
      _loaded = true;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('stitches', _stitches);
    await prefs.setInt('rows', _rows);
    await prefs.setInt('seconds', _seconds);
    await prefs.setStringList('projects', _projects);
    await prefs.setStringList('recipes', _recipes);
  }

  void _changeCounter({int stitches = 0, int rows = 0}) {
    setState(() {
      _stitches = (_stitches + stitches).clamp(0, 999999).toInt();
      _rows = (_rows + rows).clamp(0, 999999).toInt();
    });
    _save();
  }

  void _toggleTimer() {
    if (_running) {
      _ticker?.cancel();
      setState(() => _running = false);
      _save();
      return;
    }
    setState(() => _running = true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
      if (_seconds % 10 == 0) _save();
    });
  }

  void _resetCounters() {
    setState(() {
      _stitches = 0;
      _rows = 0;
    });
    _save();
  }

  Future<void> _addItem(List<String> list, String label) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(label),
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
    if (value == null || value.isEmpty) return;
    setState(() => list.add(value));
    await _save();
  }

  String get _timeLabel {
    final hours = _seconds ~/ 3600;
    final minutes = (_seconds % 3600) ~/ 60;
    final seconds = _seconds % 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Início', 'Contador', 'Projetos', 'Receitas'];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _palePink,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.pets_rounded, color: _pink),
            ),
            const SizedBox(width: 10),
            Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tab,
              children: [
                _home(),
                _counter(),
                _listPage(
                  title: 'Seus projetos',
                  subtitle: 'Acompanhe cada peça do começo ao acabamento.',
                  icon: Icons.shopping_bag_outlined,
                  items: _projects,
                  onAdd: () => _addItem(_projects, 'Novo projeto'),
                ),
                _listPage(
                  title: 'Receitas',
                  subtitle: 'Guarde suas receitas e instruções favoritas.',
                  icon: Icons.menu_book_outlined,
                  items: _recipes,
                  onAdd: () => _addItem(_recipes, 'Nova receita'),
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.plus_one_rounded), label: 'Contador'),
          NavigationDestination(icon: Icon(Icons.work_outline_rounded), label: 'Projetos'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Receitas'),
        ],
      ),
    );
  }

  Widget _home() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFE6EF), Color(0xFFFFF3F7)]),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Um ponto de cada vez.', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 6),
              const Text('Seu cantinho para organizar e acompanhar o crochê.', style: TextStyle(color: _ink)),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => setState(() => _tab = 1),
                icon: const Icon(Icons.add),
                label: const Text('Abrir contador'),
                style: FilledButton.styleFrom(backgroundColor: _pink, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _statCard('Pontos', '$_stitches', Icons.grid_4x4_rounded)),
          const SizedBox(width: 12),
          Expanded(child: _statCard('Carreiras', '$_rows', Icons.layers_outlined)),
        ]),
        const SizedBox(height: 12),
        _statCard('Tempo nesta sessão', _timeLabel, Icons.timer_outlined),
        const SizedBox(height: 20),
        const Text('Seu espaço de criação', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 10),
        _quickLink(Icons.work_outline_rounded, 'Projetos', '${_projects.length} cadastrados', 2),
        _quickLink(Icons.menu_book_outlined, 'Receitas', '${_recipes.length} salvas', 3),
      ],
    );
  }

  Widget _counter() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Contador de crochê', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 6),
        const Text('Toque no botão grande a cada ponto ou carreira.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 20),
        _counterCard('Pontos', _stitches, () => _changeCounter(stitches: 1), () => _changeCounter(stitches: -1), Icons.grid_4x4_rounded),
        const SizedBox(height: 14),
        _counterCard('Carreiras', _rows, () => _changeCounter(rows: 1), () => _changeCounter(rows: -1), Icons.layers_outlined),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cronômetro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 10),
              Center(child: Text(_timeLabel, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, fontFeatures: []))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: _toggleTimer,
                icon: Icon(_running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(_running ? 'Pausar' : 'Iniciar'),
                style: FilledButton.styleFrom(backgroundColor: _pink, foregroundColor: Colors.white),
              )),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _resetCounters,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Zerar pontos e carreiras'),
          ),
        ),
      ],
    );
  }

  Widget _counterCard(String title, int value, VoidCallback add, VoidCallback remove, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: _pink),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          ]),
          const SizedBox(height: 12),
          Text('$value', style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(onPressed: remove, icon: const Icon(Icons.remove)),
            const SizedBox(width: 24),
            IconButton.filled(
              onPressed: add,
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(backgroundColor: _pink, foregroundColor: Colors.white),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _palePink, borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: _pink),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.black54)),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
          ])),
        ]),
      ),
    );
  }

  Widget _quickLink(IconData icon, String title, String subtitle, int tab) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: _pink),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => setState(() => _tab = tab),
      ),
    );
  }

  Widget _listPage({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<String> items,
    required VoidCallback onAdd,
  }) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Adicionar'),
          style: FilledButton.styleFrom(backgroundColor: _pink, foregroundColor: Colors.white),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Card(child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 20),
            child: Column(children: [
              Icon(icon, size: 38, color: _pink),
              const SizedBox(height: 10),
              const Text('Ainda não há itens por aqui.', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Use o botão acima para adicionar o primeiro.', style: TextStyle(color: Colors.black54), textAlign: TextAlign.center),
            ]),
          ))
        else
          ...items.asMap().entries.map((entry) => Card(
            child: ListTile(
              leading: CircleAvatar(backgroundColor: _palePink, child: Icon(icon, color: _pink)),
              title: Text(entry.value, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  setState(() => items.removeAt(entry.key));
                  _save();
                },
              ),
            ),
          )),
      ],
    );
  }
}
