# Isadora Radar

Plugin para a barra do Omarchy que acompanha os canais **@IsadoraGameOver** (lives) e **@IsadoraGameOverLives** (vídeos/clipes). O manifesto segue o contrato v1 de `service` + `bar-widget`; o serviço roda no processo persistente `omarchy-shell` e o painel usa cores, fontes e superfícies do tema ativo do Omarchy.

## O que está implementado

- Monitor central em Python, gerenciado por uma unidade systemd de usuário para sobreviver a fechamentos/reinícios do shell e do painel. Faz consultas sequenciais, grava estado com substituição atômica e limita o intervalo a 90–3600 segundos.
- Consulta pública à aba `/streams` do canal de lives com `yt-dlp`; feed Atom do YouTube para vídeos, título, ID, data e miniatura. Primeira leitura do feed inicia o histórico sem alertar vídeos antigos.
- Alertas para 2h, 1h, 30min, 15min, 5min e início; horários em UTC. No primeiro encontro de uma live, limiares vencidos são consumidos sem replay. IDs e alertas persistem em `~/.local/state/isadora-radar/` com permissões restritas.
- Notificações Quickshell empilhadas, sem timeout, fechadas manualmente e com clique para abrir URLs HTTPS válidas do YouTube. Fechamento não altera os alertas futuros.
- Cartões personalizados com acento vermelho para lives e roxo para vídeos, thumbnail, brilho/sombra, hover e animações de entrada, saída e reordenação. Os avisos continuam na fila até fechamento manual; o excedente fica contabilizado e aparece quando os cartões da frente são fechados. Os fechados ficam no histórico local (até 500).
- Widget nativo do Omarchy, painel com status, vídeos, contador, referência de fuso, controles e configurações persistentes.
- Widget minimalista com ícone de globo na barra e painel nativo em abas separadas **Mundo**, **Lives** e **Clipes**; a lista de clipes é compacta e não se mistura com a programação de lives.
- A aba **Mundo** coloca o botão da live logo abaixo do globo e mostra os dois clipes mais recentes em seguida. O globo exibe um relógio em cada uma das 62 regiões de fuso do conjunto geográfico (mais Belém como referência local): a hora agendada de início ou **AO VIVO** durante a transmissão. As cidades são pontos de referência de fuso, não localizações atribuídas à streamer.
- Globo minimalista em projeção ortográfica esférica, com coordenadas 3D rotacionadas matematicamente e desenho Canvas 2D. Mostra costas geográficas e limites reais de fusos civis como contornos sobre a esfera, além de graticulado, marcadores de cidades/fusos, arrasto, rotação suave e zoom. Os limites são simplificados abaixo da resolução visual e ficam em `data/timezone-boundaries.json`. Essa implementação evita o crash reproduzido no renderizador Qt Quick 3D 6.12. O fuso selecionado é uma **referência de horário**, sem alegar localização física da streamer.
- Recuperação do processo do monitor, logs no journal do shell e alternativa de unidade systemd de usuário.

## Limites técnicos conhecidos

1. `liveBroadcasts.list` não é uma API pública para canais de terceiros: a documentação oficial exige OAuth do proprietário do canal. O plugin não pede credenciais e usa o extrator público do YouTube via `yt-dlp`. O YouTube pode mudar/limitar essa interface e não há garantia de que todo evento agendado ou cancelamento fique visível publicamente.
2. Para notificações de início, a detecção depende da atualização pública de `live_status` pelo YouTube e do intervalo configurado. Um computador desligado durante o início não recebe notificação retroativa.
3. Os contornos de fusos vêm de `timezone-boundary-builder` (variante `now`, versão 2026f), que compila limites baseados principalmente em OpenStreetMap. É uma representação dos fusos civis atuais, com aproximações possíveis sobretudo em áreas desabitadas e águas. O arquivo compacto de desenho é gerado de `data/timezones-now.geojson.zip`; o dataset é ODbL, veja `data/timezones-ODbL.txt`.
4. O desfoque real do fundo de notificações depende do compositor/configuração do Hyprland; os cartões usam transparência e bordas glassmorphism quando esse efeito não está exposto ao plugin.
5. A renderização atual do globo não depende de Qt Quick 3D: no ambiente testado, ativar `View3D` abortava o processo do Quickshell dentro de `QSSGGlobalRenderNodeData::reindex`.

Esses limites são deliberados e visíveis: não há API key falsa, localização inventada ou polígonos geográficos desenhados à mão.

## Dependências

- Omarchy shell com plugins Quattro (`omarchy plugin validate` foi executado neste ambiente).
- Python 3.11+ (biblioteca padrão; sem pacotes Python de terceiros).
- `yt-dlp` para descobrir lives públicas e resolver o canal de vídeos.
- `xdg-open` para abrir links.

## Instalação

No Arch/Omarchy:

```sh
sudo pacman -S yt-dlp
./scripts/install.sh
```

O instalador copia para `~/.config/omarchy/plugins/community.isadora-radar/` e habilita o plugin com `omarchy plugin enable community.isadora-radar`. Se o repositório estiver publicado, a instalação oficial também pode ser feita com `omarchy plugin add URL_DO_REPOSITORIO --enable`.

O widget aparece na seção direita da barra como um pequeno ícone de globo. Clique nele para abrir o painel na aba **Mundo**; use as abas **Lives** e **Clipes** para navegar separadamente. Para reposicionar, use a interface de layout de widgets do Omarchy. O shell normalmente recarrega arquivos locais; se não, rode `omarchy restart shell`.

O instalador habilita `isadora-radar.service` no systemd do usuário para iniciar no login. O serviço Quickshell separado só apresenta as notificações visuais. Assim, reiniciar o shell não cria monitores duplicados.

O blur personalizado do Hyprland é **opcional**. Durante a instalação, o script pergunta se você quer habilitá-lo; a resposta padrão é **não**. Se responder não, nenhum arquivo em `~/.config/hypr/` é alterado. Em instalações sem terminal interativo, o blur também fica desabilitado por padrão; para consentir explicitamente em automações, use `ISADORA_ENABLE_HYPR_BLUR=yes ./scripts/install.sh`.

Se responder sim, o instalador cria `~/.config/hypr/isadora-radar.lua` apenas quando esse caminho ainda não existe e acrescenta um bloco marcado em `hyprland.lua` somente se a referência ainda não estiver presente. Antes de editar `hyprland.lua`, salva uma cópia com data em `~/.local/state/isadora-radar/hyprland-backups/`. Nunca substitui um módulo existente que não tenha o marcador do Isadora Radar. A desinstalação remove somente o bloco marcado pelo instalador (ou o par exato de linhas criado por versões antigas), cria backup antes da edição e preserva referências ou módulos ainda usados por linhas não gerenciadas.

## Atualizar, remover e diagnosticar

- Atualização pelo repositório instalado: `omarchy plugin update community.isadora-radar`.
- Atualização de checkout local: executar `./scripts/install.sh` novamente; a versão anterior é preservada como backup.
- Remover plugin: `./scripts/uninstall.sh`. O estado, configurações e backups do Hyprland ficam em `~/.local/state/isadora-radar/`.
- Diagnóstico: entre no diretório do plugin e execute `./scripts/diagnostics.sh`; veja logs do monitor com `journalctl --user -u isadora-radar.service -f` e do painel com `journalctl --user -b | rg 'community.isadora-radar|quickshell'`.
- Recuperação: desabilite com `omarchy plugin disable community.isadora-radar`, remova o backup defeituoso se necessário, restaure o diretório anterior e reinicie `omarchy restart shell`.

## Dados e licenças

- `data/world-coastlines.json` e `data/cities.json`: arquivos derivados dos dados incluídos no painel Omarchy Elsewhen; o projeto Omarchy é distribuído sob licença MIT. Consulte [omacom/omarchy](https://github.com/omacom/omarchy) e mantenha estes arquivos com o plugin.
- `data/zone.tab`: tabela de localidades da base de fusos IANA tzdb; veja [iana.org/time-zones](https://www.iana.org/time-zones).
- `data/timezones-now.geojson.zip`: polígonos de `timezone-boundary-builder`, variante `now` (2026f), sob ODbL. A cópia da licença está em `data/timezones-ODbL.txt`; fonte e documentação: [evansiroky/timezone-boundary-builder](https://github.com/evansiroky/timezone-boundary-builder). A textura `data/earth.png` é gerada com `python3 data/build_earth.py`.
- A textura é gerada localmente por `data/build_earth.py`.
- O plugin é MIT, veja [LICENSE](LICENSE).

## Desenvolvimento e verificações

```sh
omarchy plugin validate .
python3 -m unittest discover -s tests -v
python3 -m compileall backend tests
```

A API `liveBroadcasts.list` exige OAuth para o canal dono, enquanto o feed Atom é usado para uploads. Não há credenciais no código. Nenhum HTML/título de vídeo é interpretado como markup nos cartões.
