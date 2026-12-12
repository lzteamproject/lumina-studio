# Changelog — Lumina Studio & PulseLyrics

Todas as mudanças notáveis do **Lumina Studio** (by `lzteamproject`) e do wallpaper interativo **PulseLyrics** são registradas neste arquivo.

---

## [v1.0.2] — 2026-12-12

### ✨ Novidades no Wallpaper **PulseLyrics**
- **+10 novas fontes de display (total: 29 fontes):** adicionadas *Pacifico*, *Cinzel Decorative*, *Oswald*, *Shrikhand*, *Press Start 2P*, *Abril Fatface*, *Rubik Glitch*, *Caveat*, *Audiowide* e *Teko* integradas aos pacotes `Auto`, `Editorial`, `Anime`, `Cyber`, `Retro 80s`, `Brutal`, `Street`, `Idleglance` e `Minimal`.
- **Efeitos cinéticos e partículas individuais por palavra cantada (EN + PT):**
  - `love / heart / kiss / amor / coração / beijo` → pulso luminoso rosado + **corações (`♥ ♡ ❤`) subindo** direto da palavra.
  - `down / fall / drop / cair / descer / fundo / chão` → queda com gravidade e quique elástico.
  - `spin / spinning / turn / around / girar / roda` → giro 360° suave.
  - `up / rise / fly / sky / subir / voar / céu` → flutuação suave para o alto.
  - `jump / bounce / pular / saltar` → pulo elástico com aterrissagem.
  - `fast / run / speed / correr / rápido` → dash inclinado de velocidade (`skewX`).
  - `fire / burn / flame / fogo / chama / queimar` → brilho quente + **faíscas/brasas** subindo da palavra.
  - `star / shine / glow / sun / moon / estrela / brilhar / luz` → clarão + **estrelinhas cintilantes (`✦ ★ ✧`)**.
  - `rain / cry / tear / chuva / chorar / lágrima` → **gotículas ciano** caindo da palavra.
  - `ice / snow / cold / gelo / neve / frio` → brilho gelado + **flocos (`❄ ✦`)**.
  - `music / song / sing / dance / música / cantar / dançar` → balanço rítmico + **notas musicais (`♪ ♫ ♬`)**.
  - `boom / explode / thunder / trovão / raio` → impacto + flash + **raios (`⚡ ✦`)**.
- **Motor de captura de áudio refinado (Kick + Grave + Estéreo + BPM ao vivo):**
  - Detector calibrado combinando **sub-grave + grave encorpado** com **rejeição de agudos, vozes finas e pratos**, garantindo que o *Beat Shake* só dispare nas batidas reais.
  - Separação em 5 bandas + campo **Estéreo (L/R)** + estimador de **BPM ao vivo** + auto-recuperação rápida de áudio.
- **Efeito Fisheye / Lente Curva 3D mais profundo:** centro mais recuado e laterais/cantos mais projetados para frente, criando sensação de profundidade 3D mais envolvente.

### 🎨 Novidades no **Lumina Studio**
- **Nova Aba `Correção de Bugs` (`troubleshooter.ps1`) + Auto-Reparo para Qualquer Build do Windows 11:**
  - Diagnóstico automático em tempo real de **Permissões UWP (`ALL APPLICATION PACKAGES` `S-1-15-2-1`)**, **Injeção DWM (`dwm.exe`)**, **Símbolos PDB da Microsoft** (para builds `22H2`, `23H2`, `24H2`, `25H2` e `26H2`), **Transparência do Windows**, **Conflitos de Taskbar** (`ExplorerPatcher`, `StartAllBack`, `TranslucentTB`, `RoundedTB`), **62 Mods** e **Bridge 38372**.
  - Botão **`⚡ Reparar Tudo (1 Clique)`** + 6 reparos direcionados para corrigir automaticamente quando temas do Windhawk não aplicam em outros PCs.
- **Perfil Padrão Oficial Completo com Todos os Micro-Ajustes (`padrao-oficial.json` + `config.default.json`):**
  - Salva e aplica por padrão na instalação todas as configurações exatas do Lumina Studio, temas base (`Down Aero` & `Matter`), todos os micro-ajustes do **PulseLyrics** e todos os **62 mods + micro-ajustes + `Include: dwm.exe`** do Windhawk.
- **Bridge `.exe` + Extensão YouTube Music 100% Autônoma (Zero Better Lyrics!):**
  - `KineticLyricsBridge.exe` e a extensão oficial agora são **sempre instalados por padrão** no núcleo do app, iniciados automaticamente na instalação, registrados no boot do Windows e monitorados continuamente pelo vigia `monet-sync.ps1`.
  - A extensão **`PulseLyrics — YouTube Music Live Bridge`** agora funciona **100% sozinha** (lê diretamente o player HTML5 do YouTube Music, legendas/CC nativas e busca letras sincronizadas no LRCLIB em segundo plano — **sem precisar do Better Lyrics**!).
  - Assistente de primeiro uso abre direto na etapa de ativar no navegador já com o caminho copiado no `Ctrl+V`.
- **Instalação Automática Completa dos 62 Mods Padrão do Windhawk (`windhawk-sync-preset.ps1`):**
  - Agora o instalador oficial baixa, compila em paralelo multi-core (64-bit e 32-bit via `clang++`), registra, ativa e aplica **todas as configurações exatas dos 62 mods padrão** automaticamente na instalação (com fallback direto oficial do Windhawk caso `winget` falhe).
  - Adicionado também o botão **`⬇ Sincronizar 62 Mods Padrão`** na aba **Windhawk** para restaurar ou instalar os mods faltando em 1 clique.
- **Editor Completo do PulseLyrics (17 Seções / 84 Ajustes Finos em PT-BR):**
  - Todas as configurações do Wallpaper Engine acessíveis ao vivo dentro do app, reorganizadas em ordem lógica com nomes claros e descrições em português.
  - Seletor visual de cores (`ColorDialog`) com prévia em tempo real e botão **`↺` (Restaurar padrão)** individual em cada ajuste.
- **Fundo Idle (sem música) direto no card inicial do Estúdio PulseLyrics:** botões de 1 clique para escolher **Imagem / GIF** ou **Vídeo MP4 / WebM** de descanso sem abrir as configurações avançadas.
- **Áudio Espacial, Surround 7.1 & Plugins de Qualidade (aba Som e Áudio FX):**
  - 6 modos espaciais 100% balanceados em ambos os lados (`Channel: all`): *Estéreo Puro*, *Palco Amplo*, *Dolby Atmos 3D Virtual*, *DTS:X Surround 7.1*, *Sala de Concerto* e *Gaming 360°*.
  - Botões de 1 clique para *Som Espacial Windows 11*, *HeSuVi 7.1 HRTF*, *FxSound Enhancer (winget)*, *Peace EQ*, *Dolby Access* e *DTS Sound Unbound*.
- **Biblioteca de Sons Online (Repositórios da Internet):**
  - Catálogo integrado com **100+ pacotes completos `.wav`** (Windows clássico, macOS, Android, Games, Abstract, Entertainment) com busca, prévia e aplicação em 1 clique.
  - Download direto por URL (`.wav`, `.zip`, `.ths`) + atalhos para repositórios gratuitos.
- **Alerta inteligente de Windhawk fechado:** detecta automaticamente ao abrir o app se o Windhawk está parado e oferece iniciar em 1 clique, manter fechado ou marcar *"Não me lembrar novamente"*.
- **Aurora da aba `Sobre` aprimorada:** bordas com fade radial suave (`OpacityMask`) integradas ao fundo e 4 bolinhas degradê respirando em opacidade.

### 🐛 Correções
- **Áudio FX balanceado (L+R):** corrigido problema que silenciava um lado do fone ao aplicar efeitos; agora 100% simétrico via `Channel: all`.
- **Seleção visual de chips corrigida:** corrigido bug de serialização `OrderedDictionary` no PowerShell 5.1 que mantinha o preset anterior marcado visualmente.
- **Barra de progresso do Catálogo Windhawk:** corrigido o `ControlTemplate` dos botões `Pill`/`PillTonal` para exibir a barra azul animada e porcentagem real (`Baixando %` → `Compilando %` → `Instalado ✓`).
- **Contraste no modo escuro:** corrigidos `ComboBox` e seleções laterais no Editor PulseLyrics e Windhawk para leitura nítida em qualquer tema.
- **Verificador de atualizações blindado:** adicionado fallback público sem rate-limit caso a API REST do GitHub retorne `403`.
- **Catálogo Windhawk sincronizado em tempo real:** corrigida atualização instantânea do status `● Instalado` / `Desinstalar` ao instalar ou remover mods pelo app ou pelo Windhawk oficial (padrão e portátil).
- **Sincronização silenciosa dos 62 Mods Padrão com barra de progresso no botão:** ocultada a janela preta do PowerShell e corrigido o escape de aspas do `clang++` em múltiplos núcleos (`RunspacePool`), garantindo compilação e aplicação 100% confiáveis em qualquer PC.
- **Layout Single-Monitor padrão no PulseLyrics & Detecção universal do Wallpaper Engine:** corrigido layout padrão do PulseLyrics para monitor único (`layoutmode: single`) evitando cortes em outros monitores, e adicionada detecção automática do Wallpaper Engine em qualquer disco/biblioteca da Steam para exibir sempre o card **Estúdio PulseLyrics**.

---

## [v1.0.1] — 2026-12-12
- Nova aba **Sobre** estilo HyperOS 4 com aurora animada, especificações de hardware em grid Bento e verificador de atualizações/dependências.
- Melhorias no **Assistência do Dispositivo** com ações avançadas de performance, **Cores nativas do Windows 11** e **Padrão Oficial + Criador de Novos Temas**.
- Atualização do `README.md` com capturas de tela, aviso de compatibilidade Windows 11 26H2, badges YouTube Music & Spotify e nota de transparência.

---

## [v1.0.0] — 2026-12-12
- Lançamento inicial público do **Lumina Studio** (`lzteamproject`) + **PulseLyrics** (`kinetic_lyrics_ytm`) + instalador oficial 1-clique (`Inno Setup`) + extensão YouTube Music + assinatura `SHA256SUMS.txt`.
