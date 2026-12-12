# ✨ Lumina Studio — Suite Material You 3 para Windows 11

![Windows 11 Only](https://img.shields.io/badge/OS-Windows%2011%20Only-0078D4?style=for-the-badge&logo=windows11&logoColor=white)
![Tested Build](https://img.shields.io/badge/Testado%20em-Windows%2011%2026H2%20(26300.10248)-6E56CF?style=for-the-badge)
![YouTube Music](https://img.shields.io/badge/Suporte-YouTube%20Music-FF0000?style=for-the-badge&logo=youtubemusic&logoColor=white)
![Spotify](https://img.shields.io/badge/Suporte-Spotify-1DB954?style=for-the-badge&logo=spotify&logoColor=white)
![License](https://img.shields.io/badge/Licen%C3%A7a-MIT-2EA043?style=for-the-badge)
![Author](https://img.shields.io/badge/Created%20by-lzteamproject-1F2328?style=for-the-badge)

Transforme o **Windows 11** em uma experiência **Material You 3 (Monet)** completa com instalação em **1 clique**: cores dinâmicas extraídas do papel de parede (ou da música tocando), Dock flutuante, Menu Iniciar e Pesquisa harmonizados, **Windhawk Hub** com previews oficiais e catálogo integrado de 1.000+ mods, Áudio FX, Assistência do Dispositivo e o wallpaper interativo **PulseLyrics**.

> [!WARNING]
> **⚠️ COMPATIBILIDADE — EXCLUSIVO PARA WINDOWS 11**
> - Este projeto é **exclusivo para Windows 11** (não funciona no Windows 10 ou versões anteriores).
> - **Versão testada:** desenvolvido e testado exclusivamente no **Windows 11 26H2 (Build `26300.10248`)**.
> - **Outras versões do Windows 11** (como 22H2, 23H2, 24H2 ou 25H2) **não foram testadas oficialmente** — alguns estilos visuais do Windhawk ou elementos da interface podem se comportar de forma diferente. O instalador cria automaticamente um **Ponto de Restauração do Windows** e backup antes de aplicar qualquer alteração.

> [!NOTE]
> **💬 Transparência sobre o Projeto**
> O **Lumina Studio** foi criado no *freestyle*, sem a pretensão de ser um software comercial ou algo grandioso — nasceu com carinho de um usuário que curte customizar o Windows 11 e decidiu compartilhar seu setup completo com a comunidade.  
> Este projeto também conta com o auxílio de **agentes de IA** em seu desenvolvimento, automações e organização, sempre testado e refinado na prática no dia a dia. Sugestões, feedbacks construtivos e contribuições são muito bem-vindos!

---

## 📸 Capturas de Tela

### Papéis de Parede & Estúdio **PulseLyrics**
![Lumina Studio — Papéis de Parede e PulseLyrics](docs/screenshots/01-wallpapers-pulselyrics.jpg)

### Windhawk Hub — Temas dos Stylers com Previews Oficiais
![Windhawk Hub — Temas e Previews Oficiais](docs/screenshots/02-windhawk-temas-preview.png)

### Windhawk Hub — Meus Mods com Modo Simples (Visual) & Avançado
![Windhawk Hub — Meus Mods e Modo Simples](docs/screenshots/03-windhawk-meus-mods.jpg)

### Windhawk Hub — Catálogo Oficial Integrado (1.000+ Mods) + Painel de Detalhes
![Windhawk Hub — Catálogo Integrado com Painel Lateral de Detalhes](docs/screenshots/04-windhawk-catalogo-detalhes.jpg)

---

## 🎨 O que vem incluído

- **🎨 Engine Monet (OKLCH):** extrai paletas automáticas do papel de parede do Windows, do Wallpaper Engine ou da capa da música em reprodução (*Music Monet*), atualizando ícones squircle, Menu Iniciar, Pesquisa, Notificações, Explorador de Arquivos, pastas, janelas e tela de bloqueio.
- **🪟 Barra de Tarefas / Dock + Pesquisa Espelhada:** Dock flutuante estilo macOS/Android com animações suaves de ocultar e painel de Pesquisa (`SearchHost`) harmonizado com o Menu Iniciar.
- **🧩 Windhawk Hub Completo:**
  - Galeria organizada de **Temas & Previews Oficiais** para todos os Stylers (Barra de Tarefas, Menu Iniciar, Notificações, Configurações e Explorador de Arquivos).
  - Gerenciador de **todos os mods instalados** com preview oficial + **Modo Simples** (switches e menus visuais para leigos) e **Modo Avançado**.
  - **Catálogo integrado com 1.000+ mods oficiais:** veja foto, propriedades e *"Como funciona"* no Painel Lateral de Detalhes e baixe/compile/instale em 1 clique direto no app.
- **🎧 Som & Áudio FX:** pacotes de som (Pixel, OneUI, Material, Glass) + equalizador de 10 bandas, Bass Boost, Surround e integração opcional com **Equalizer APO**.
- **🛡️ Assistência do Dispositivo:** limpeza profunda, otimização de RAM, inicialização, discos e integração com **Microsoft PC Manager**.
- **🎵 PulseLyrics + Extensão YouTube Music:** wallpaper interativo autoral de letras sincronizadas no beat da música com **Captura Automática (Closed Captions / Auto-CC)** opcional e **Tutorial Interativo em 4 passos** baixando a extensão direto deste GitHub (sem lojas de terceiros).
- **🔄 Atualizações Automáticas no App:** verifica e instala novas Releases diretamente pela aba **Atualizações**.
- **♻️ Backup e Desinstalador Automático:** cria Ponto de Restauração e backup do Windhawk antes de instalar, com desinstalação limpa pelo Painel de Controle.

---

## 🚀 Instalação Rápida (1 Clique)

1. Acesse a aba **[Releases](https://github.com/lzteamproject/lumina-studio/releases)** e baixe **`LuminaStudio-Setup-v1.0.0.exe`**.
2. *(Opcional)* Confirme a autenticidade do arquivo usando o hash oficial publicado em `SHA256SUMS.txt` (veja [SECURITY.md](SECURITY.md)).
3. Execute o instalador *(caso o Windows SmartScreen apareça por ser um projeto independente, clique em **Mais informações → Executar assim mesmo**)*.
4. Escolha **Instalação Completa** e clique em **Instalar**. Pronto!

> **Nota sobre Wallpaper Engine:** o Wallpaper Engine é um aplicativo pago da Steam e não é redistribuído neste pacote. Se você já o tiver instalado, o instalador configura o **PulseLyrics** automaticamente; caso contrário, tudo funciona normalmente com o papel de parede nativo do Windows (ou com o **Lively Wallpaper**, gratuito na aba *Atualizações*).

---

## 🛠️ Compilar Localmente

```powershell
# Requer Inno Setup 6 (winget install JRSoftware.InnoSetup)
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
```

Os artefatos oficiais são gerados em `dist/`:
- `LuminaStudio-Setup-v1.0.0.exe`
- `PulseLyrics-YTM-Extension-v1.0.0.zip`
- `SHA256SUMS.txt`

---

## 🔒 Segurança e Privacidade

Consulte [SECURITY.md](SECURITY.md) para detalhes de verificação SHA-256, política de zero telemetria e arquitetura estritamente local (`127.0.0.1`).

---

## 📄 Licença

Distribuído sob a licença **MIT** — criado por **lzteamproject**. Veja [LICENSE](LICENSE) para mais detalhes.
