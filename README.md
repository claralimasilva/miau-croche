# Miau Crochê

Aplicativo Android em Flutter para acompanhar projetos de crochê, contar pontos e carreiras, registrar tempo de trabalho e organizar receitas.

## Funcionalidades planejadas

- Contador de pontos e carreiras com incremento, decremento e reinício.
- Cronômetro por projeto.
- Projetos com progresso e observações.
- Biblioteca de receitas com materiais e instruções.
- Persistência local, sem exigir conexão com a internet.
- Exportação e importação de dados em uma etapa posterior.

## Backup, exportação e importação

O menu de backup (ícone na barra superior) permite exportar e importar um arquivo JSON sem conexão com servidor.

- O arquivo usa o identificador `miau-croche-backup` e a versão de formato `1`.
- Inclui projetos, receitas, contadores, sessões, totais legados e imagens locais encontradas no armazenamento do aplicativo.
- Referências de imagens por URL são preservadas como texto; o conteúdo remoto não é baixado.
- A seção `preferences` é reservada para preferências futuras. A versão atual não possui preferências persistentes adicionais.
- Na importação, a prévia mostra os registros e imagens. É possível mesclar por identificador (os registros do backup atualizam conflitos) ou substituir os dados atuais.
- O arquivo é validado integralmente antes da gravação. Formato, versão, estrutura, números e imagens inválidos são rejeitados.
- A versão atual aceita apenas backups de formato 1. Versões futuras deverão adicionar uma migração explícita antes de serem aceitas; arquivos desconhecidos nunca devem ser importados automaticamente.

A importação restaura os dados persistidos no aplicativo. Como a persistência usa várias chaves locais, a rotina também tenta restaurar o estado anterior caso uma gravação falhe.

## Desenvolvimento

Requer Flutter stable e Dart compatível com o SDK declarado em `pubspec.yaml`.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

O Miau Crochê é um projeto independente. Não compartilha banco de dados, identificador Android, chaves de assinatura ou pipeline de publicação com o Miau Remédios.

## Organização do código

- `lib/domain`: modelos e regras centrais do domínio.
- `lib/data`: contratos e implementação de persistência.
- `lib/core`: tema e recursos compartilhados.
- `lib/presentation`: estado, navegação, telas e componentes de interface.

