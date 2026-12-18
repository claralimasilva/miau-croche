// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'pwa_install_capability_stub.dart'
    if (dart.library.js_interop) 'pwa_install_capability_web.dart';

/// Optional iPhone/iPad instructions. Place in an existing Settings list or
/// scrollable welcome screen; does not launch a browser or prompt on its own.
class CrocheInstallHelp extends StatelessWidget {
  const CrocheInstallHelp({super.key});

  @override
  Widget build(BuildContext context) {
    if (!showCrocheInstallHelp()) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.add_to_home_screen_outlined),
      title: const Text('Instalar na tela inicial'),
      subtitle: const Text('Veja como adicionar o Miau Crochê pelo Safari.'),
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Instalar na tela inicial'),
          content: const Text(
            '1. Abra esta página no Safari.\n\n'
            '2. No menu do Safari, toque em Compartilhar e escolha '
            'Adicionar à Tela de Início. Se não vir a opção, procure em '
            'Editar Ações.\n\n'
            '3. Se aparecer Abrir como App da Web, ative essa opção. '
            'Depois toque em Adicionar.\n\n'
            'Você pode continuar usando o Miau Crochê pelo navegador '
            'sem instalar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
  }
}
