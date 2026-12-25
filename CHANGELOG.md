# Em desenvolvimento — Conta Miau

- Pontos e Carreiras agora fazem uma rolagem mecânica por algarismo ao aumentar ou diminuir; números que não mudam ficam imóveis. Um clique de contador real acompanha cada alteração manual, com opção de silenciar.

- A tela permanece ligada enquanto o Contador está aberto. No navegador, isso depende do suporte do dispositivo.
- Nos quadrinhos do contador, desfaça Pontos ou Carreiras separadamente. O topo abre a receita vinculada ou os detalhes do projeto.
- Em Projetos e Receitas, toque no card para ler os detalhes e abrir os anexos sem entrar na edição. **Editar** e **Abrir no contador** têm ações separadas.
- A tela de Contadores ficou mais enxuta, sem a frase de apresentação repetida.

- Nova seção opcional Conta e backup para guardar e reconciliar dados sem somar contadores em conflito.
- Backup manual (padrão) ou periódico a cada 7, 14 ou 30 dias, de registros e anexos pequenos (até 4 MB no JSON total), com verificação de integridade.
- Cronômetros ativos adiam a sincronização; conflitos e restauração permanecem manuais.
- Checkpoints dos widgets permanecem locais para evitar somar incrementos de outro dispositivo.
- Na aba Contador, Pontos e Carreiras aparecem lado a lado quando há espaço, sem diminuir os números ou a área de toque dos botões.
- Toque no número para definir metas opcionais de pontos e carreiras. Ao alcançá-las, você pode manter a contagem, editar a meta ou zerar só aquele valor.

# Histórico de alterações do Miau Crochê

## 1.0.21

- O app adota as fontes Quicksand e Nunito, seguindo a identidade dos demais aplicativos Miau, com funcionamento offline.
- Os widgets Android passam a usar a mesma tipografia em versões compatíveis do sistema.

## 1.0.20

- A busca de atualizações agora usa um manifesto estático com alternativa na release, sem depender do limite da API pública do GitHub.
- A verificação automática e manual compartilham cache de cinco minutos e respeitam limites temporários do serviço.
- O APK é conferido pelo SHA-256 e pelo certificado antes da instalação, sem alterar seus projetos, histórico, configurações ou Conta Miau.

## 1.0.13

- O widget ficou mais compacto, com patinha menor, contagens centralizadas e botões que acompanham o tamanho do texto.

## 1.0.12

- Nomes longos cabem no seletor de contadores, sem sobrepor a seta ou o botão de adicionar.
- O seletor evita repetir o nome do projeto quando ele é igual ao nome do contador.
- O widget ganhou uma patinha, botões arredondados e cartões para pontos, carreiras e tempo.

## 1.0.11

- As setas do widget alternam entre o contador geral e os contadores ou projetos salvos.
- O widget acompanha o modo claro ou escuro do Android.

## 1.0.10

- Exclua sessões acidentais pelo Histórico. O tempo é retirado dos totais.
- Escolha um projeto para o widget e some pontos e carreiras pela tela inicial, com o tempo do projeto visível.
- Abra o contador de cada projeto e anexe um PDF ou link de vídeo como referência.

## 1.0.9

- Corrigido o registro do widget de pontos no seletor da tela inicial do Android.

## 1.0.8

- Adicione o widget de pontos à tela inicial pelo botão “Adicionar widget” nas configurações do app.

## 1.0.7

- O modo escuro acompanha o tema do aparelho.
- O widget Android mostra os pontos do projeto em uso e abre o projeto ao tocar.
- O cronômetro avisa quando a sessão chega ao limite de tempo configurado.

## 1.0.6

### Visual
- A navegação inferior agora usa ícones mais arredondados, com a patinha no Início e um destaque rosa suave para a seção selecionada.
- Contador, projetos, histórico e receitas ganharam símbolos arredondados que combinam melhor com a identidade do aplicativo.

## 1.0.5

### Visual
- O ícone do aplicativo agora usa a mesma patinha arredondada de “Sobre”.

## 1.0.4

### Melhorias
- A tela inicial agora mostra o que mudou assim que detecta uma nova versão, como no Miau Remédios.
- O aviso de atualização apresenta os destaques em tópicos e oferece acesso direto à instalação.
- As configurações mostram “Feito por: Clara Cavalcante” e a versão instalada.
- Os botões de configurações e backup foram afastados da borda direita.
