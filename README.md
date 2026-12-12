# ✨ Lumina Studio — Suite Material You 3 para Windows 11

Transforme o Windows 11 em uma experiência **Material You 3 (Monet)** completa com instalação em **1 clique**: cores dinâmicas extraídas do papel de parede (ou da música tocando), Dock flutuante, Menu Iniciar e Pesquisa harmonizados, **Windhawk Hub** com previews oficiais, Áudio FX, Assistência do Dispositivo e o wallpaper interativo **PulseLyrics**.

---

## 🎨 O que vem incluído

- **🎨 Engine Monet (OKLCH):** extrai paletas automáticas do papel de parede do Windows, do Wallpaper Engine ou da capa da música em reprodução (*Music Monet*), atualizando ícones squircle, Menu Iniciar, Pesquisa, Notificações, Explorador de Arquivos, pastas, janelas e tela de bloqueio.
- **🪟 Barra de Tarefas / Dock + Pesquisa Espelhada:** Dock flutuante estilo macOS/Android com animações suaves de ocultar e painel de Pesquisa (`SearchHost`) harmonizado com o Menu Iniciar.
- **🧩 Windhawk Hub com Previews Oficiais:** galeria organizada em cards com os previews oficiais dos 4 Stylers (Barra de Tarefas, Menu Iniciar, Notificações e Configurações), gerenciador de mods em 2 colunas e exclusões globais de jogos/apps.
- **🎧 Som & Áudio FX:** pacotes de som (Pixel, OneUI, Material, Glass) + equalizador de 10 bandas, Bass Boost, Surround e integração opcional com **Equalizer APO**.
- **🛡️ Assistência do Dispositivo:** limpeza profunda, otimização de RAM, inicialização, discos e integração com **Microsoft PC Manager**.
- **🎵 PulseLyrics + Bridge (Opcional):** wallpaper interativo de letras sincronizadas que reagem ao beat da música — instalado automaticamente se o **Wallpaper Engine** for detectado no PC (o estúdio do PulseLyrics no app fica oculto por padrão caso você use outro papel de parede).
- **♻️ Backup e Desinstalador Automático:** cria Ponto de Restauração e backup do Windhawk antes de instalar, com desinstalação limpa pelo Painel de Controle.

---

## 🚀 Instalação Rápida (1 Clique)

1. Acesse a aba **[Releases](../../releases)** aqui no GitHub e baixe o arquivo **`LuminaStudio-Setup-v1.0.0.exe`**.
2. Execute o instalador *(caso o Windows SmartScreen apareça por ser um projeto independente, clique em **Mais informações → Executar assim mesmo**)*.
3. Escolha o perfil (**Instalação Completa** recomendada) e clique em **Instalar**.
4. Pronto! O **Lumina Studio** abrirá automaticamente e já estará disponível no Menu Iniciar.

> **Requisitos:** Windows 11 (22H2 / 23H2 / 24H2+).  
> **Nota sobre Wallpaper Engine:** o Wallpaper Engine é um aplicativo pago da Steam e não é redistribuído neste pacote. Se você já o tiver instalado, o instalador configura o **PulseLyrics** automaticamente; caso contrário, tudo funciona normalmente com o papel de parede nativo do Windows.

---

## 🛠️ Compilar o Instalador Localmente

```powershell
# Requer Inno Setup 6 (winget install JRSoftware.InnoSetup)
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
```

O instalador final será gerado em `dist\LuminaStudio-Setup-v1.0.0.exe`.

---

## 📁 Estrutura do Repositório

```text
lumina-studio/
├── app/
│   ├── scripts/          # Interface WPF + Engine Monet em PowerShell/C#
│   ├── presets/          # Configuração padrão curada (config.default.json)
│   └── assets/           # Pacotes de sons e cursores animados
├── windhawk/             # Perfil curado de mods visuais do Windhawk
├── extras/
│   ├── kinetic-lyrics-ytm/     # Wallpaper interativo PulseLyrics (Wallpaper Engine)
│   └── kinetic-lyrics-bridge/  # Bridge C# + Extensão para navegador
├── installer/            # Script Inno Setup 6 + pós-instalação e desinstalador
├── .github/workflows/    # Build e Release automático via GitHub Actions
├── build.ps1             # Script 1-clique para compilar o .exe
└── publish-github.ps1    # Script 1-clique para publicar no GitHub + Releases
```

---

## 📄 Licença

Distribuído sob a licença **MIT**. Veja [LICENSE](LICENSE) para mais detalhes.
