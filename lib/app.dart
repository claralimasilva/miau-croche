// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/crochet_repository.dart';
import 'presentation/main_shell.dart';

class MiauCrocheApp extends StatelessWidget {
  const MiauCrocheApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Miau Crochê',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        home: MainShell(repository: LocalCrochetRepository()),
      );
}
