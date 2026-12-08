# Miau Crochê

Aplicativo Android em Flutter para acompanhar projetos de crochê, contar pontos e carreiras, registrar tempo de trabalho e organizar receitas.

## Funcionalidades planejadas

- Contador de pontos e carreiras com incremento, decremento e reinício.
- Cronômetro por projeto.
- Projetos com progresso e observações.
- Biblioteca de receitas com materiais e instruções.
- Persistência local, sem exigir conexão com a internet.
- Exportação e importação de dados em uma etapa posterior.

## Desenvolvimento

Requer Flutter stable e Dart compatível com o SDK declarado em `pubspec.yaml`.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

O Miau Crochê é um projeto independente. Não compartilha banco de dados, identificador Android, chaves de assinatura ou pipeline de publicação com o Miau Remédios.
