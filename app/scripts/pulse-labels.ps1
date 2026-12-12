# Lumina Studio — Nomes, organização lógica e descrições em Português (PT-BR)
# para todas as 17 seções e 84 ajustes finos do papel de parede PulseLyrics.

$script:PulseGroupOrder = @(
    'g_general', 'g_style', 'g_colour', 'g_pal', 'g_fx', 'g_beat',
    'g_part', 'g_idle', 'g_idle_scr', 'g_camera', 'g_audio',
    'g_lyrics', 'g_trans', 'g_ytm', 'g_info', 'g_screens', 'g_perf'
)

$script:PulseGroupMeta = @{
    g_general  = @{ title = 'Geral & Perfil';             desc = 'Escolha rápida do equilíbrio entre qualidade visual cinematográfica e uso de GPU/FPS.' }
    g_style    = @{ title = 'Estilo & Composição';        desc = 'Presets prontos, organização das palavras na tela, transições e coreografia da música.' }
    g_colour   = @{ title = 'Fundo & Cores';              desc = 'Imagem ou modo de fundo, escurecimento e cor de destaque automática pela capa do álbum.' }
    g_pal      = @{ title = 'Paleta, Glow & Dissolve';    desc = 'Tom das cores das letras, granulado de filme analógico, brilho nas bordas e efeito dissolve.' }
    g_fx       = @{ title = 'Fontes, Estilos & Vetores';  desc = 'Tipografia das letras, transições de fonte, acabamento visual e vetores reativos ao áudio.' }
    g_beat     = @{ title = 'Beat, Shake & Distorção';    desc = 'Estilo de pulso no bumbo, tremor de câmera (shake), distorção de graves e motion blur.' }
    g_part     = @{ title = 'Luzes & Partículas';         desc = 'Iluminação dinâmica (aurora, bordas, flare), partículas e efeitos reativos às palavras cantadas.' }
    g_idle     = @{ title = 'Personagem PNG, AMV & Lente';desc = 'Personagem PNG/GIF/WebM flutuante, efeitos estilo AMV, chuva atmosférica e lente curva.' }
    g_idle_scr = @{ title = 'Tela de Descanso & Relógio'; desc = 'Papel de parede estático/GIF ou vídeo MP4/WebM e relógio elegante quando nada está tocando.' }
    g_camera   = @{ title = 'Câmera & Movimento';         desc = 'Movimentação dinâmica de câmera acompanhando o ritmo e as frases da letra.' }
    g_audio    = @{ title = 'Reação à Música & Clima';    desc = 'Sensibilidade geral à batida, flashes de luz e adaptação automática ao clima da música.' }
    g_lyrics   = @{ title = 'Letras & Sincronização';     desc = 'Provedor de letras, ajuste fino de adiantamento/atraso em milissegundos e auto-sync vocal.' }
    g_trans    = @{ title = 'Tradução das Letras';        desc = 'Exibe a tradução sincronizada abaixo da letra original em tempo real.' }
    g_ytm      = @{ title = 'YouTube Music & Bridge';     desc = 'Integração ao vivo com YouTube Music e extensão do navegador para sincronia exata.' }
    g_info     = @{ title = 'Informações da Música';      desc = 'Capa, título, artista, altura acima da barra de tarefas e comportamento ao pausar.' }
    g_screens  = @{ title = 'Monitores & Telas';          desc = 'Configuração para múltiplos monitores, papel de cada tela e grade de alinhamento.' }
    g_perf     = @{ title = 'Desempenho Avançado';        desc = 'Teto manual de FPS e modo ultraleve para notebooks ou jogos pesados.' }
}

$script:PulsePropMeta = @{
    perfprofile = @{ name = 'Perfil de Qualidade / Desempenho'; desc = 'Alterna entre Ultra-Light (30 FPS), Balanced (60 FPS) e Recording Ultra (máxima fidelidade)' }
    preset      = @{ name = 'Preset de Estilo Visual';          desc = 'Aplica um pacote completo pronto (Minimal, Cyberpunk, AMV, Sakura, Pastel, Synthwave…)' }
    layout      = @{ name = 'Disposição das Palavras';          desc = 'Define como as palavras da letra são distribuídas na tela' }
    transition  = @{ name = 'Estilo de Transição';              desc = 'Tipo de animação usada na entrada e saída de cada verso' }
    chaos       = @{ name = 'Nível de Caos nos Layouts';        desc = 'Proporção de layouts criativos e imprevisíveis durante a música'; unit = '%' }
    choreo      = @{ name = 'Coreografia da Música';            desc = 'Muda a energia visual automaticamente entre verso, refrão e ponte' }
    carry       = @{ name = 'Palavras Compartilhadas Viajam';   desc = 'Palavras repetidas deslizam suavemente para a próxima frase' }
    camera      = @{ name = 'Modo da Câmera';                   desc = 'Define como a câmera acompanha e enquadra as letras' }
    camamount   = @{ name = 'Frequência de Movimento da Câmera';desc = 'Controla o quanto a câmera se move entre frases e batidas'; unit = '%' }
    bgmode      = @{ name = 'Tipo de Fundo (com música)';       desc = 'Arte do álbum desfocada, gradiente dinâmico, imagem própria ou cor sólida' }
    bgfile      = @{ name = 'Imagem de Fundo Personalizada';    desc = 'Arquivo de imagem usado quando o tipo de fundo for imagem personalizada' }
    bgcolor     = @{ name = 'Cor de Fundo Personalizada';       desc = 'Cor sólida exibida quando o fundo estiver no modo Cor Personalizada' }
    dim         = @{ name = 'Escurecimento do Fundo';           desc = 'Aumenta o contraste deixando o fundo mais escuro para destacar as letras'; unit = '%' }
    autoaccent  = @{ name = 'Cor de Destaque pela Capa';        desc = 'Extrai automaticamente a cor principal da capa da música tocando' }
    accent      = @{ name = 'Cor de Destaque Manual';           desc = 'Cor usada nas luzes e letras quando a cor automática estiver desligada' }
    invert      = @{ name = 'Inverter Cores (Telas Transparentes)'; desc = 'Inverte claro/escuro para displays transparentes ou tema claro' }
    provider    = @{ name = 'Fonte das Letras';                 desc = 'Escolha o provedor preferencial (Auto, Better Lyrics, LRCLIB, NetEase…)' }
    offset      = @{ name = 'Ajuste Fino de Sincronia (ms)';    desc = 'Valores positivos adiantam a letra; negativos atrasam'; unit = ' ms' }
    autosync    = @{ name = 'Auto-Sincronia Vocal (Experimental)'; desc = 'Tenta alinhar automaticamente a letra com a entrada da voz' }
    reactivity  = @{ name = 'Sensibilidade à Batida (Beat)';    desc = 'Controla a intensidade com que luzes, fundo e letras reagem ao grave'; unit = '%' }
    flashes     = @{ name = 'Explosões de Luz & Drops';         desc = 'Ativa clarões suaves e swells luminosos nos drops da música' }
    moodon      = @{ name = 'Estilo Guiado pelo Clima (Mood)';  desc = 'Adapta cores e velocidade automaticamente ao ritmo e energia da faixa' }
    lastfmkey   = @{ name = 'Chave API Last.fm (Opcional)';     desc = 'Opcional: melhora a detecção de gênero e clima da música' }
    showinfo    = @{ name = 'Mostrar Informações da Música';    desc = 'Exibe capa, título, artista e barra de progresso no rodapé' }
    hudlift     = @{ name = 'Altura do HUD (acima da Dock)';    desc = 'Sobe as informações da música para não sobrepor a barra de tarefas'; unit = '%' }
    infosize    = @{ name = 'Tamanho das Informações da Música';desc = 'Escala do bloco de capa, título e controles'; unit = '%' }
    idleclock   = @{ name = 'Mostrar Relógio sem Música';       desc = 'Exibe o relógio elegante quando nada estiver tocando' }
    clock24     = @{ name = 'Formato 24 Horas';                 desc = 'Alterna entre relógio 24h (14:30) e 12h (2:30 PM)' }
    clocksize   = @{ name = 'Tamanho do Relógio';               desc = 'Ajusta o tamanho da fonte do relógio no modo descanso'; unit = '%' }
    pausemode   = @{ name = 'Ao Pausar a Música';               desc = 'Define se escurece a tela ou entra no modo descanso quando pausado' }
    layoutmode  = @{ name = 'Modo de Telas';                    desc = 'Tela única ou configuração estendida para múltiplos monitores' }
    role        = @{ name = 'Função da Tela Única';             desc = 'Exibição principal, feed vertical de letras ou painel lateral' }
    monitors    = @{ name = 'Mapa de Monitores';                desc = 'Layout WxH@X,Y (use :main para o monitor principal)' }
    showscreens = @{ name = 'Mostrar Grade & Diagnóstico';      desc = 'Exibe bordas de alinhamento, FPS e diagnóstico de áudio na tela' }
    ytmbridge   = @{ name = 'Ativar Bridge do YouTube Music';   desc = 'Recebe tempo exato e letras sincronizadas direto da extensão do navegador' }
    ytmport     = @{ name = 'Porta Local da Bridge';            desc = 'Porta local de comunicação (padrão: 38372)' }
    ytmprefer   = @{ name = 'Priorizar Better Lyrics / Unison'; desc = 'Prefere letras palavra-por-palavra do YouTube Music no modo Auto' }
    fontpack    = @{ name = 'Pacote de Fontes';                 desc = 'Define a família tipográfica usada nas letras (Editorial, Anime, Cyber, Street…)' }
    fontmorph   = @{ name = 'Transição / Morfismo de Fonte';    desc = 'Alterna ou transforma a fonte na palavra ativa para efeito cinético' }
    textstyle   = @{ name = 'Acabamento Visual do Texto';       desc = 'Estilo de preenchimento das letras (Pastel, Neon, Gradiente, Chrome, Limpo…)' }
    vecmode     = @{ name = 'Vetores Reativos no Fundo';        desc = 'Ondas, anéis, faíscas ou HUD geométrico reagindo ao som' }
    vecamt      = @{ name = 'Intensidade / Opacidade dos Vetores'; desc = 'Controla a visibilidade das formas vetoriais no fundo'; unit = '%' }
    beatmode    = @{ name = 'Estilo de Reação ao Beat';         desc = 'Tipo de pulso no grave (Punch, Strobe, Cinema, Bounce, ZoomCut, Rave…)' }
    shakemode   = @{ name = 'Modo de Tremor (Shake)';           desc = 'Tipo de impacto na batida (Kick, Direcional, Glitch, Grave, Terremoto)' }
    shakeamt    = @{ name = 'Força do Tremor (Shake)';          desc = 'Ajuste fino da intensidade do balanço na batida'; unit = '%' }
    pngfile     = @{ name = 'Arquivo do Personagem (PNG / GIF / WebM)'; desc = 'Imagem recortada ou animação exibida em primeiro plano' }
    pngmode     = @{ name = 'Quando Exibir o Personagem';       desc = 'Sempre visível, apenas em pausas instrumentais ou oculto' }
    pngscale    = @{ name = 'Tamanho do Personagem';            desc = 'Ajuste fino da escala do personagem na tela'; unit = '%' }
    pngx        = @{ name = 'Posição Horizontal do Personagem'; desc = 'Move o personagem para esquerda ou direita'; unit = '%' }
    pngy        = @{ name = 'Posição Vertical do Personagem';   desc = 'Move o personagem para cima ou para baixo'; unit = '%' }
    pngglow     = @{ name = 'Brilho de Contorno (Rim-Light)';   desc = 'Halo luminoso ao redor do personagem acompanhando a cor da música'; unit = '%' }
    pngmotion   = @{ name = 'Respiração / Parallax Suave';      desc = 'Movimento orgânico de flutuação do personagem'; unit = '%' }
    pngbeat     = @{ name = 'Pulo do Personagem no Beat';       desc = 'Faz o personagem pulsar levemente em cada batida forte' }
    idlefx      = @{ name = 'Efeitos AMV Idleglance';           desc = 'Transições splash e explosões estilizadas estilo edit AMV' }
    idlestreaks = @{ name = 'Raios Verticais de Luz no Beat';   desc = 'Feixes luminosos verticais ciano/dourado nas batidas fortes' }
    idletear    = @{ name = 'Glitch RGB Horizontal nos Kicks';  desc = 'Corte rápido de aberração cromática em batidas pesadas' }
    idlerain    = @{ name = 'Chuva Atmosférica Estilo Anime';   desc = 'Gotas sutis diagonais com brilho cinematográfico' }
    fisheye     = @{ name = 'Intensidade da Lente Curva / Fisheye'; desc = 'Aplica curvatura de lente cinematográfica na cena'; unit = '%' }
    lensstyle   = @{ name = 'Formato da Curvatura da Lente';    desc = 'Define o perfil óptico da lente curva' }
    fisheyebeat = @{ name = 'Pulso da Lente nos Graves';        desc = 'A curvatura da lente pulsa nos kicks e drops (usa mais GPU)' }
    trmode      = @{ name = 'Modo de Tradução';                 desc = 'Ativa ou desativa legendas traduzidas em tempo real' }
    trlang      = @{ name = 'Idioma da Tradução';               desc = 'Idioma alvo para exibir abaixo da letra original' }
    lowpower    = @{ name = 'Modo Ultraleve (Notebooks)';       desc = 'Reduz efeitos pesados de GPU para economizar bateria/recursos' }
    fpscap      = @{ name = 'Limite de FPS / Frame Pacing';     desc = 'Controla a taxa máxima de quadros por segundo do wallpaper' }
    lightmode   = @{ name = 'Iluminação Dinâmica';              desc = 'Aurora fluida, brilho nas bordas, flare anamórfico ou lasers' }
    partmode    = @{ name = 'Sistema de Partículas';            desc = 'Brasas, pétalas de sakura, neve, estrelas, faíscas ou matrix' }
    partamt     = @{ name = 'Densidade e Brilho das Partículas';desc = 'Quantidade e intensidade luminosa das partículas na tela'; unit = '%' }
    lyricfx     = @{ name = 'Efeitos Semânticos pela Letra';    desc = 'Muda partículas ao cantar palavras como fogo, chuva, trovão, amor, gelo…' }
    clockstyle  = @{ name = 'Estilo do Relógio (Modo Descanso)';desc = 'Relógio minimalista Anurati/Mond ou clássico quando sem música' }
    clocklang   = @{ name = 'Idioma da Data / Dia da Semana';   desc = 'Define o idioma exibido no calendário do relógio' }
    idlebgmode  = @{ name = 'Tipo de Fundo sem Música (Idle)';  desc = 'Imagem/GIF estático, vídeo MP4/WebM animado ou fundo escuro' }
    idlebgfile  = @{ name = 'Imagem / GIF de Descanso (Idle)';  desc = 'Arquivo exibido quando nenhuma música está tocando' }
    idlevidfile = @{ name = 'Vídeo Animado de Descanso (MP4/WebM)'; desc = 'Vídeo em loop suave quando nenhuma música está tocando' }
    idlebgdrift = @{ name = 'Zoom / Movimento Lento na Imagem Idle'; desc = 'Cria um movimento suave (Ken Burns) na imagem de descanso' }
    idledim     = @{ name = 'Escurecimento do Fundo Idle';      desc = 'Escurece o papel de parede de descanso para destacar o relógio'; unit = '%' }
    idleposy    = @{ name = 'Posição Vertical do Relógio';      desc = 'Sobe ou desce o relógio na tela de descanso'; unit = '%' }
    clockcolor  = @{ name = 'Cor do Relógio';                   desc = 'Cor principal dos números e texto da data' }
    idlefade    = @{ name = 'Tempo de Transição (Fade In/Out)'; desc = 'Suavidade ao entrar/sair do modo descanso (ex: 12 = 1.2s)'; unit = ' ×0.1s' }
    colorpal    = @{ name = 'Paleta de Cores das Letras';       desc = 'Define a harmonia cromática das palavras (Pastel, Lavender, Sunset, Mint…)' }
    dissolvefx  = @{ name = 'Efeito de Dissolve / Fusão';       desc = 'Como as palavras se desfazem ao sair da tela (Cubos, Suave, Off)' }
    grainamt    = @{ name = 'Brilho de Borda + Granulado Analógico'; desc = 'Halation suave nas letras + textura cinematográfica de filme'; unit = '%' }
    motionblur  = @{ name = 'Motion Blur Direcional';           desc = 'Desfoque de movimento cinematográfico nas transições e batidas' }
    bassdist    = @{ name = 'Distorção Líquida de Graves';      desc = 'Ondulação orgânica nas letras sincronizada com o sub-grave' }
    bassdistamt = @{ name = 'Intensidade da Distorção de Graves'; desc = 'Ajuste fino da força do efeito líquido no grave'; unit = '%' }
}
