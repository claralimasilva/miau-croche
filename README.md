# Miau Crochê

Aplicativo desenvolvido em Flutter para organizar projetos de crochê, acompanhar receitas, contar pontos e carreiras e registrar o tempo dedicado a cada peça.

## Identidade visual

A tipografia compartilhada com o Miau Treino usa Quicksand nos títulos e Nunito nos textos e controles. As fontes e suas licenças OFL são incluídas no aplicativo, sem dependência de internet. Os widgets Android usam as fontes locais a partir da API 26 e a fonte do sistema em versões anteriores.

## Capturas de tela

Telas do app com dados de exemplo (capturas anteriores à atualização de tipografia).

| Tela | Modo claro | Modo escuro |
| --- | --- | --- |
| Projetos | <img src="docs/capturas/projetos-claro.webp" width="200" alt="Lista de projetos com busca e filtro por status, em modo claro"> | <img src="docs/capturas/projetos-escuro.webp" width="200" alt="Lista de projetos com busca e filtro por status, em modo escuro"> |
| Contador | <img src="docs/capturas/contador-claro.webp" width="200" alt="Contador de pontos e carreiras com metas, em modo claro"> | <img src="docs/capturas/contador-escuro.webp" width="200" alt="Contador de pontos e carreiras com metas, em modo escuro"> |
| Cronômetro | <img src="docs/capturas/cronometro-claro.webp" width="200" alt="Cronômetro de sessão em andamento com limite de tempo, em modo claro"> | <img src="docs/capturas/cronometro-escuro.webp" width="200" alt="Cronômetro de sessão em andamento com limite de tempo, em modo escuro"> |

## Funcionalidades

### Projetos e receitas
- Criar, editar, consultar e excluir projetos.
- Registrar status, datas, observações, imagens, quantidade de fio e informações de tensão/amostra.
- Pesquisar projetos e filtrar por status.
- Manter uma biblioteca de receitas com materiais, instruções e favoritos.
- Pesquisar receitas e associá-las aos projetos.

### Contadores
- Contadores independentes por projeto para pontos e carreiras.
- Incrementar, decrementar e desfazer a última alteração.
- Impedir valores negativos e reiniciar contadores.
- Definir metas e acompanhar o progresso.

### Cronômetro, histórico e estatísticas
- Iniciar, pausar, retomar e finalizar sessões por projeto.
- Recuperar uma sessão ativa após fechar e reabrir o aplicativo.
- Consultar o histórico cronológico de sessões.
- Acompanhar tempo total e quantidade de sessões por projeto, além de estatísticas gerais.

### Backup offline
- Exportar e importar os dados em arquivo JSON, sem depender de servidor.
- Incluir projetos, receitas, contadores, sessões e imagens locais disponíveis.
- Pré-visualizar o conteúdo antes da importação.
- Mesclar registros por identificador ou substituir os dados atuais.
- Validar formato, versão, estrutura, campos numéricos e imagens antes de restaurar.

O backup usa o identificador `miau-croche-backup` e a versão de formato `1`. Imagens referenciadas por URL são preservadas como referências; o conteúdo remoto não é baixado. A versão atual aceita apenas o formato 1. Versões futuras precisarão de migração explícita; arquivos desconhecidos não devem ser importados automaticamente.

A importação restaura os dados persistidos no aplicativo. Como a persistência usa várias chaves locais, a rotina também tenta restaurar o estado anterior caso uma gravação falhe.

## Requisitos

- Flutter stable com Dart compatível com a restrição declarada em `pubspec.yaml` (`>=3.10.0 <4.0.0`).
- Android SDK para executar ou compilar o aplicativo localmente.
- Para o pipeline Android do GitHub Actions: Java 21 e Gradle 9.5.0. O workflow prepara o Gradle Wrapper antes do build.

Identidade Android:
- Nome: **Miau Crochê**
- Application ID / namespace: `com.clara.miaucroche`

O Miau Crochê é um projeto independente. Não compartilha banco de dados, identificador Android, chave de assinatura ou pipeline de publicação com o Miau Remédios.

## Desenvolvimento e testes

Na raiz do projeto:

```bash
flutter pub get
dart format .
flutter analyze
flutter test
flutter run
```

Para verificar a formatação sem alterar arquivos:

```bash
dart format --set-exit-if-changed .
```

O CI executa instalação de dependências, formatação, análise estática e testes automatizados. O workflow de qualidade está em `.github/workflows/quality-checks.yml`.

## Versão web

No PC, abra pelo navegador. No iPhone, abra no Safari e use **Compartilhar → Adicionar à Tela de Início**. O endereço oficial deverá usar HTTPS: a instalação e alguns recursos do navegador dependem disso. Não é necessário instalar o APK.

Os widgets, as notificações nativas e o instalador de atualizações do Android continuam exclusivos do Android. Projetos e contagens locais ficam neste navegador; limpar os dados do site pode apagá-los. Faça exportações regularmente ou use a Conta Miau. A instalação não garante funcionamento offline.

Para testar a versão web, execute `bash scripts/build-web.sh` e sirva `build/web` (por exemplo, `python3 -m http.server 8037 --directory build/web`). No GitHub Actions, o workflow **Flutter Web** gera um artefato para revisão sem publicar um site nem um APK.

## APK e GitHub Actions

O workflow `.github/workflows/build-apk.yml` gera o APK release e seu checksum SHA-256.

- Pull requests para `main` executam as verificações de formatação, análise e testes no workflow de qualidade.
- Em pushes para `main`, o workflow Android exige a assinatura estável, compila o APK, calcula o checksum e publica uma release versionada automaticamente quando há uma nova versão a publicar.
- Execuções manuais do workflow Android compilam e disponibilizam o artefato assinado, sem criar uma release automaticamente.
- A release contém `miau-croche.apk`, `miau-croche.apk.sha256` e `version.json`. Os artefatos de build ficam disponíveis no GitHub Actions por 30 dias.

Para consultar ou baixar os artefatos, acesse a aba **Actions** do repositório e abra a execução correspondente.

## Atualização dentro do aplicativo

O app consulta dois manifestos HTTPS estáticos (sem token ou API REST pública):
- `https://claralimasilva.github.io/miau-croche/version.json`
- `https://github.com/claralimasilva/miau-croche/releases/latest/download/version.json`

O manifesto contém o identificador do app, tag estável, versionCode quando conhecido, URL do APK, URL do arquivo SHA-256, hash SHA-256 e novidades da versão. A verificação automática ao abrir e a manual em Ajustes compartilham cache local de cinco minutos e respeitam Retry-After e X-RateLimit-Reset por origem. A versão mais recente válida das duas fontes é selecionada. Falhas de conexão não são confundidas com ausência de atualizações.

A atualização verifica o checksum do manifesto, o arquivo de checksum da release, a integridade do APK e o certificado fixado, e exige um versionCode superior ao instalado. O instalador do Android confirma a atualização; não há reinstalação destrutiva nem mudança no banco de dados/Conta Miau.

O workflow Android inclui o manifesto na release estável e aciona `android-version-pages.yml`. Em **Settings → Pages → Build and deployment → Source**, selecione **GitHub Actions** (uma vez, se ainda não estiver configurado). O workflow pode ser executado manualmente para reparar a publicação do Pages ou preparar um manifesto de release antiga. O asset da release continua funcionando se Pages estiver indisponível. Versões instaladas que ainda usam a API antiga podem precisar de uma atualização manual única pelo APK da release.

O atualizador de APK é exclusivo do Android. O build web não gera nem usa o manifesto de versão Android.

Testes do gerador: `python3 -m unittest discover -s scripts -p 'test_*.py'`.

## Assinatura Android

Todos os APKs distribuídos devem usar o mesmo keystore dedicado do Miau Crochê. Não gere outra chave para uma atualização: o Android só permite atualizar uma instalação existente quando o identificador do pacote e o certificado de assinatura são compatíveis.

O repositório não deve conter o keystore, senhas ou conteúdo Base64. Configure estes GitHub Actions repository secrets em **Settings → Secrets and variables → Actions**:

- `ANDROID_KEYSTORE_BASE64`: conteúdo Base64 do arquivo `miau-croche-upload.jks`.
- `ANDROID_KEYSTORE_PASSWORD`: senha do keystore.
- `ANDROID_KEY_ALIAS`: alias da chave ( `miau-croche` ).
- `ANDROID_KEY_PASSWORD`: senha da chave.

O pacote de assinatura fornecido para este projeto contém o keystore e as instruções para configurar os segredos. Guarde uma cópia segura e offline do arquivo original e das credenciais. Nunca envie esses arquivos ao Git ou a issues/PRs.

As verificações de pull request não precisam dos segredos de assinatura. Os builds de distribuição falham se algum segredo estiver ausente; não publicam silenciosamente um APK com outro certificado.

Para publicação na Google Play, configure o Play App Signing e registre esta chave como chave de upload. Mantenha a chave de upload original protegida e com backup.

## Organização do código

- `lib/domain`: modelos e regras centrais do domínio.
- `lib/data`: contratos e implementação de persistência.
- `lib/core`: tema e recursos compartilhados.
- `lib/presentation`: estado, navegação, telas e componentes de interface.

## Próximas etapas

A atualização interna e as notificações com som da issue [#13](https://github.com/claralimasilva/miau-croche/issues/13) já possuem implementação. O aplicativo atualmente mantém os dados localmente; backup/exportação permite transferi-los manualmente entre dispositivos.

## Conta e backup (experimental)

A Conta Miau é opcional e usa o projeto compartilhado `miau-apps`. Em Configurações > Conta e backup, entre e sincronize manualmente. Conflitos são resolvidos por registro, sem somar contadores. O backup local continua disponível. Fotos e PDFs locais são incluídos no backup privado até o limite de 4 MB do JSON total, com verificação SHA-256. Arquivos maiores devem ser preservados por exportação offline. A sincronização aguarda o encerramento de sessões ativas. Escolha somente manual (padrão) ou backup a cada 7, 14 ou 30 dias. O backup periódico exige uma primeira sincronização manual e ocorre quando o app estiver em uso após o prazo; não roda com o app fechado. Alterações que exigem restauração ou resolução de conflitos permanecem manuais. Temas de widget e permissões do Android são locais de cada dispositivo. Não use como única cópia dos dados.
