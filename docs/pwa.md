# Miau Crochê no navegador

- Gere o bundle com `flutter build web`. Em hospedagem sob subpasta, use `flutter build web --base-href /miau-croche/`. Sirva o conteúdo de `build/web` por HTTPS (localhost serve para testes).
- No iPhone/iPad, abra no Safari e escolha **Compartilhar → Adicionar à Tela de Início**. Se a versão do iOS mostrar **Abrir como App da Web**, ative essa opção e confirme em **Adicionar**. Veja a [ajuda oficial da Apple](https://support.apple.com/pt-br/guide/iphone/iphea86e5236/ios).
- Uso no navegador continua disponível, sem instalação automática. O manifesto e os ícones também permitem que navegadores compatíveis ofereçam a opção de instalar pelo próprio menu.
- Não registramos service worker de cache próprio. A abertura sem conexão **não é garantida**. Não confunda persistência de projetos no navegador com disponibilidade offline do bundle.
- Em produção, use `Cache-Control: no-cache` para `index.html`, `flutter_bootstrap.js`, `manifest.json`, scripts e assets sem hash. Reserve cache longo/imutável apenas para arquivos com hash de conteúdo. Publique o bundle em conjunto e evite que o cache do CDN devolva o HTML antigo após atualizar. Ver [Flutter Web FAQ](https://docs.flutter.dev/platform-integration/web/faq).
- Widgets nativos do Android não fazem parte da versão web. Instalar o atalho não transforma a página em APK/iOS nativo; login, armazenamento e backup dependem da versão web e do navegador.

## Integração do aviso

Importe `presentation/widget/pwa_install_help.dart` no shell e inclua `const CrocheInstallHelp()` numa lista rolável (por exemplo, nos Ajustes ou na tela inicial). A ajuda só é oferecida em navegadores do iPhone/iPad, não toma espaço quando já aberta como app da web e só abre as instruções após um toque.
