# Arruma PC 2.0 🧹

Arruma e mantém os PCs do laboratório: limpa, mostra **quanto foi limpo**, desinstala apps, repara o Windows e se atualiza.

> **Cuidado com o seu próprio PC.** O ArrumaPC limpa a Área de Trabalho da conta em que roda. Não dispare o `/auto` no PC do professor sem simular antes.

## 1. Instalar

**Pelo pendrive:** abra `Claudes\ArrumaPC`, dois cliques em `Instalar.bat`, aceite o administrador (só desta vez) e confira os `[ok]`. Se já tinha a versão 1.0, é só rodar por cima.

**Pelo Veyon:** coloque a pasta num compartilhamento (ex.: `\\PROFESSOR\ArrumaPC`) → **Executar programa** → `"\\PROFESSOR\ArrumaPC\Instalar.bat"` → aceite o administrador em cada PC pelo Controle remoto. Se o Veyon não mostrar essa janela, faça pelo pendrive.

| Onde | O quê |
|---|---|
| `C:\Users\Public\ArrumaPC` | O programa usado pelo Veyon e pelos alunos. Eles só escrevem em `logs\`. |
| `C:\Program Files\ArrumaPC` | Cópia protegida: é esta que o `Ctrl+Alt+L`, a tarefa do sistema e as janelas de administrador usam. |
| `C:\ProgramData\ArrumaPC\pedido.json` | Onde o app pede algo à tarefa do sistema. |
| Agendador de Tarefas | `ArrumaPC-Sistema` |
| Menu Iniciar | `Arruma PC` (`Ctrl+Alt+L`), que só **abre** a janela |

Instale sempre pelo pendrive: o instalador se recusa a rodar da pasta Pública, que os alunos podem alterar.

## 2. Comandos (Veyon → Executar programa, com as aspas)

```
"C:\Users\Public\ArrumaPC\ArrumaPC.bat" /auto
```

| Comando | O que faz |
|---|---|
| *(nada)* | Abre a janela |
| `/auto` | Arruma sem perguntar; janelinha com resumo que fecha em 10 s |
| `/silencioso` | Igual, sem janela |
| `/simular` | Só mostra o que o `/auto` faria |
| `/navegadores` | Limpa os navegadores. **Recusado** se `permitirNavegadoresPorComando` não for `true` no config |
| `/atualizar` | Atualiza pelo GitHub |
| `/atualizar "\\servidor\pasta\ArrumaPC.zip"` | Atualiza por arquivo. Num PC instalado precisa de administrador |

Apagar projetos e desinstalar apps **não** têm comando: só pela janela, com seleção.

Logs: `C:\Users\Public\ArrumaPC\logs` (aberto pelo `Ctrl+Alt+L`: `%LOCALAPPDATA%\ArrumaPC\logs`).

## 3. Esc e segundo plano

- Nada rodando: **Esc** (ou ✕) fecha.
- Algo rodando: **Esc esconde** e o trabalho continua, com ícone perto do relógio. Clique nele (ou `Ctrl+Alt+L`) para voltar. Ao terminar, aparece um aviso e o app se encerra. Se faltar você confirmar algo, ele espera até 15 minutos.
- Com uma pergunta na tela, Esc = Cancelar.

## 4. Arrumação (centro)

- **Área de Trabalho** – tudo vai para a Lixeira, menos os atalhos da lista e os projetos usados nos últimos 120 dias, que ficam no canto direito. À esquerda: Lixeira → Chrome → Unity Hub.
- **Downloads e Documentos** – arquivos sem uso há mais de 90 dias. Ignora projetos. "Uso" = a data mais recente entre gravação, acesso e criação.
- **Projetos antigos** – a pasta inteira é uma unidade e só sai se **nenhum** arquivo foi usado em 120 dias. Tipos: Unity, Android Studio, Unreal, Godot, Visual Studio, Git, Blender (com `.blend1/.blend2`), Adobe, Figma. Há dois tipos que **só protegem** (Node, Python, CMake, Flutter, Maven, Gradle solto, `.vscode`, `.idea`…): nunca são apagados.
- **Caches de ferramentas** (desligado) – Adobe Media Cache, Gradle e Blender, apagados de vez. Emuladores e SDKs do Android nunca são tocados.
- **Temporários** – Temp do usuário e do Windows, apagados de vez. Em uso ou com menos de 1 hora ficam.
- **Prefetch** – só `*.pf`. Pode deixar a próxima abertura dos programas um pouco mais lenta.
- **Esvaziar Lixeira** (desligado) – só itens com mais de 7 dias, e antes do resto.

O selo **sistema** indica que parte da tarefa precisa do `Instalar.bat`. Sem ele, essa parte é pulada com aviso, sem pedir administrador. Itens da Área de Trabalho pública vão para `C:\Program Files\ArrumaPC\quarentena` por 30 dias.

**Liberado agora** = apagado de vez. **Foi para a Lixeira** só libera espaço quando ela for esvaziada. O que não cabe na Lixeira é pulado (o Windows apagaria de vez).

## 5. Limpeza Intensa (gaveta da esquerda) ⚠

Não tem Lixeira e não volta. Sempre mostra o que será apagado e pergunta se você tem certeza (Sim ou Não).

- **Navegadores** – Chrome, Edge, Firefox, Brave e Opera **do usuário atual**: contas, senhas, cookies, histórico e extensões. Fecha os navegadores abertos.
- **Todos os projetos do disco** – pede **administrador** e abre uma janela com todos os projetos de todos os discos e usuários. Filtre por tipo, procure, ordene clicando no título da coluna e marque. Antes de apagar, mostra quais programas serão fechados (trabalho não salvo se perde). Pastas do Windows, Program Files, AppData, SDKs, emuladores e jogos nunca entram na busca.

## 6. Apps (gaveta da direita)

Marque e clique em **Desinstalar**. Apps do PC inteiro pedem administrador uma vez por lote. Com 🔒 = protegidos (`apps.protegidos`) ou sem desinstalador.

## 7. Manutenção (faixa de baixo)

- **Drivers** – mostra o hardware e procura no Windows Update; você marca e a tarefa do sistema instala. Há um botão para o site oficial da placa de vídeo.
- **Reparar Windows** – *Rápido* (segundos; fecha as pastas abertas) para quando Win+E, Ctrl+Z etc. param. *Profundo* (15 a 40 min): DISM e SFC.
- **Atualizar app** – pelo GitHub ou por `.zip`. Preserva `config.json` e `logs\`, guarda a versão atual em `backup\` e restaura sozinho se algo falhar.

### Publicar uma versão no GitHub

1. Aumente o número em `version.json` (ex.: `2.1.0`).
2. Dentro da pasta do ArrumaPC, gere o pacote e o código de conferência (PowerShell):

```powershell
Compress-Archive -Path ArrumaPC.bat, ArrumaPC.ps1, Atualizador.ps1, Instalar.bat, Desinstalar.bat, README.md, config.json, version.json, modulos -DestinationPath ArrumaPC.zip -Force
(Get-FileHash ArrumaPC.zip -Algorithm SHA256).Hash | Set-Content ArrumaPC.zip.sha256
```

3. No GitHub: **Releases → New release**, tag `v2.1.0`, escreva o que mudou e anexe os dois arquivos.
4. No `config.json` do pendrive: `"github": "usuario/ArrumaPC"`, e rode o `Instalar.bat` nos PCs uma vez.

Quem puder publicar nesse repositório controla os PCs: proteja a conta com verificação em duas etapas. Uma versão que mude a tarefa agendada ainda pede `Instalar.bat`.

## 8. Configurações

Edite o `config.json` **do pendrive** (barras duplas: `C:\\Pasta`) e rode o `Instalar.bat` de novo. Com erro de digitação, o app avisa e não limpa nada.

| Opção | Para quê |
|---|---|
| `diasInatividade` / `diasProjetos` | 90 / 120 |
| `considerarUltimoAcesso` | Antivírus pode "tocar" nos arquivos e fazê-los parecer recentes. Se quase nada for limpo, use `false` |
| `usarLixeira` | `false` = apagar de vez |
| `tarefasAuto` | O que roda no `/auto` |
| `pastasLimpar`, `pastasProjetos` | Onde procurar |
| `tiposProjeto` | `deteccao`: `pasta` ou `arquivo`. `pastas`/`arquivos` = todos obrigatórios; `qualquerPasta`/`qualquerArquivo` = basta um; `extras` = finais de arquivos que vão junto; `processos` (aceita `*` e `java:gradle`); `apagavel: false` = só protege |
| `exclusoes` | Nunca tocar: nome (`Adobe`) ou caminho |
| `cachesFerramentas` | Só pastas dentro do perfil com "cache" no nome |
| `areaDeTrabalho.*` | Atalhos, exclusões, `cantoDosProjetos` (`superior-direito` / `inferior-direito`) |
| `limpezaIntensa.*` | Mostrar a gaveta, navegadores, permissão por comando, `exclusoesDisco` extras |
| `apps.*` | Mostrar a gaveta e lista protegida |
| `lixeira.diasParaEsvaziar`, `sistema.*`, `temporarios.*` | Prazos |
| `teclaDeAtalho`, `diasRetencaoLogs`, `github` | Outros |

## 9. Roteiro de teste (um PC só)

1. Conta Lab A: `ArrumaPC.bat /simular`. Leia o log.
2. `Instalar.bat`. Abra com `Ctrl+Alt+L`: deve dizer **Tarefa do sistema: instalada**. Clique em **Simular**.
3. Crie arquivos e um projeto Unity de teste na Área de Trabalho → **Arrumar agora**. Confira a Lixeira, os ícones e o canto.
4. Clique em **Simular** e aperte **Esc**: o ícone aparece perto do relógio e o aviso vem no final.
5. Limpeza Intensa: limpe o navegador de uma conta de teste.
6. **Procurar projetos**: apague só um projeto de teste.
7. Drivers → **Procurar atualizações**. Reparar → **Rápido**.
8. `/auto` pelo Veyon só nesse PC. Depois nos outros.

## 10. Desinstalar

`Desinstalar.bat` (pendrive) remove a tarefa, o atalho e as pastas. Se a quarentena tiver arquivos, ela é mantida.

## 11. Próximos passos (ainda NÃO implementado)

Botão **Configurações (⚙)** na barra superior, abrindo uma janela no mesmo estilo, com abas:

### 11.1 Geral

- Editar pela interface as opções do `config.json` (dias de inatividade, exclusões, tarefas do `/auto`, tecla de atalho), com validação antes de salvar.

### 11.2 Área de trabalho

- Editor do layout usado pela tarefa "Arrumar a Área de Trabalho": adicionar atalhos (procurar um `.exe` ou escolher entre os apps instalados), remover e reordenar, com prévia em grade.
- **Modo simples:** ordem com auto-organizar.
- **Modo livre:** posições exatas pela API do Shell (`IShellWindows.FindWindowSW` com `SWC_DESKTOP` → `IFolderView` → `GetItemPosition` / `SelectAndPositionItems`, com auto-organizar desligado), via `Add-Type` em C#. Pesquisar a abordagem e confirmar no Windows 10 e 11 LTSC.

### 11.3 Wallpaper

- Escolher a imagem (copiada para `wallpapers\` dentro da pasta do app) e o estilo: preencher, ajustar ou centralizar.
- Aplicar ao usuário atual com `SystemParametersInfo`.
- **Fixar para todos os usuários**, pela tarefa do sistema, com PersonalizationCSP (`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP`: `DesktopImagePath`/`DesktopImageStatus` e, opcionalmente, `LockScreenImagePath`/`LockScreenImageStatus`). Os alunos não conseguem trocar.
- O `/auto` reaplica o wallpaper se a opção estiver ligada.

### 11.4 PC e usuários

- **Renomear o PC** pela tarefa do sistema, validando o nome (até 15 caracteres, letras/números/hífen, não só números), com sugestão de padrão (ex.: `LAB-PC01`) e aviso de reinicialização.
- Avisar que, se o Veyon cadastra os PCs pelo nome, a lista dele precisa ser atualizada.
- **Netplwiz:** botão que restaura a caixa "Os usuários devem digitar um nome de usuário e senha" (`HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device`, `DevicePasswordLessBuildVersion` = 0, pela tarefa do sistema) e abre o netplwiz. O ArrumaPC **não** pede nem guarda senhas.

### 11.5 Logs do sistema

- Ler (`Get-WinEvent`) os erros e críticos de System e Application dos últimos 7 ou 30 dias, agrupados por origem e com contagem.
- Explicar em português simples os mais comuns: Kernel-Power 41 (desligou sem avisar), BugCheck 1001 (tela azul), WHEA-Logger (hardware), Display 4101 (driver de vídeo travou), disco 7, 51 e 153, Application Error 1000 (app fechou sozinho).
- Mostrar se existem dumps em `C:\Windows\Minidump`.
- Botão para exportar um relatório `.txt`.
- Ações novas de admin entram na lista fechada da tarefa do sistema; o nome do PC é o único parâmetro aceito, sempre validado pelo próprio worker.

### 11.6 Atalho de teclado

- Trocar o atalho que abre o ArrumaPC (hoje `Ctrl+Alt+L`).
- **Sugestões:** 8 a 10 combinações livres, já testadas, fáceis de lembrar e difíceis de apertar sem querer (ex.: Ctrl+Alt+Shift+letra, Ctrl+Alt+tecla F).
- **Campo de captura** que mostra na hora o status, com cor e motivo:
  - 🟢 **Disponível**
  - 🔴 **Em uso no Windows:** teste com `RegisterHotKey` (registra e já libera; `ERROR_HOTKEY_ALREADY_REGISTERED` = ocupado), varredura dos `.lnk` da Área de Trabalho e do Menu Iniciar de todos os usuários (mostrando qual programa usa) e lista de reservados (Ctrl+Alt+Del, Ctrl+Shift+Esc, combinações com Win etc.).
  - 🟡 **Conflita com programa do laboratório:** lista editável no `config.json` com os atalhos dos apps de aula. Começar com Android Studio/IntelliJ (ex.: Ctrl+Alt+L = formatar código, Ctrl+Alt+S = configurações, Ctrl+Alt+O = organizar imports), Photoshop, Premiere, Unity, Blender e Chrome. Pesquisar os atalhos reais com Ctrl+Alt e Ctrl+Shift.
- Só aceitar o que o `.lnk` suporta (Ctrl/Alt/Shift + tecla, sem Win). Bloquear teclas sozinhas e combinações só com Shift.
- Ao salvar: atualizar a `Hotkey` do `.lnk` no Menu Iniciar (pela tarefa do sistema, pois fica em ProgramData), gravar no `config.json` e avisar se for preciso sair e entrar de novo na conta.
- Botão **Testar**, que mostra um aviso quando a combinação nova é pressionada.
- Corrigir o padrão: `Ctrl+Alt+L` conflita com o Android Studio. Escolher um novo que passe nos três testes.
