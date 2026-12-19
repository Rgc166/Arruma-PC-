# Arruma PC 1.3.1 🧹

Arruma e mantém os PCs do laboratório: limpa, mostra **quanto foi limpo**, desinstala apps, repara o Windows e se atualiza.

## Novidades da 1.3.1

- **Atualização pelo GitHub corrigida** – o atualizador mantém o caminho do pacote ZIP sem conflito com chamadas antigas que usam `-Zip`.

## Novidades da 1.2

- **Numeração nova:** a versão que antes se chamava 2.1.0 agora é a **1.1**, e esta é a **1.2.0**. Nos PCs que já têm a 2.x instalada, rode o `Instalar.bat` da 1.2 **uma vez, na mão**: a atualização automática compara números e acharia que 1.2 é mais antiga que 2.1. Depois disso, as próximas versões (1.3, 1.4…) chegam sozinhas.
- **Cartão único "Caches"** – Adobe, Gradle, Blender e Unreal num cartão só. O botão **Escolher** do lado abre a lista para marcar quais entram (padrão: tudo menos os shaders da Unreal).
- **Blender** – cache geral e o código compilado (`__pycache__`) dos add-ons e extensões de cada versão. Configurações, add-ons e presets ficam.
- **Unreal Engine** – projetos `.uproject` em "Projetos antigos" e na busca do disco; dentro de Caches: **lixo dos projetos** (logs, autosaves, caches; o projeto fica) e **cache de shaders** (libera muito espaço, mas a próxima abertura recompila tudo).
- **Projetos no disco mais rápido** – a lista aparece enquanto procura; tamanhos são medidos depois, em segundo plano; a pesquisa funciona durante a busca; botão de pasta abre o projeto no Explorer.
- **Atalho padrão de volta para `Ctrl+Alt+L`** – quem estava no padrão antigo (`Ctrl+Alt+F6`) muda sozinho (o atalho do Menu Iniciar é acertado no `Instalar.bat` e na checagem diária); quem escolheu outro nas Configurações continua com o seu.
- **Botão ?** – guia rápido com imagens (pasta `ajuda\`).
- **Drivers bloqueados** – a lista `driversBloqueados` impede que drivers sejam oferecidos para atualizar. Começa com a Wacom (as mesas CTL-471 e CTL-472 só funcionam juntas no driver 6.4.3-1).
- **Visual** – janela de projetos sem partes claras (barras, quadradinho do canto, caixas de marcar e dicas escuras); sobra do antigo "digite LIMPAR" removida.

> **Cuidado com o seu próprio PC.** O ArrumaPC limpa a Área de Trabalho da conta em que roda. Não dispare o `/auto` no PC do professor sem simular antes.

## 1. Instalar

**Pelo pendrive:** abra `Claudes\ArrumaPC`, dois cliques em `Instalar.bat`, aceite o administrador (só desta vez) e confira os `[ok]`. Se já tinha qualquer versão anterior (1.0, 2.0 ou 2.1), é só rodar por cima.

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
- **Caches** (desligado) – um cartão só. O botão **Escolher** abre a lista do que entra; tudo é apagado de vez e recriado pelos próprios programas. No `/auto`, cada um tem sua chave em `tarefasAuto` (`cachesFerramentas`, `cachesBlender`, `lixoUnreal`, `cacheUnreal`).
  - **Adobe e Gradle** – Adobe Media Cache e Gradle. Emuladores e SDKs do Android nunca são tocados.
  - **Blender** – `%LOCALAPPDATA%\Blender Foundation\Blender\Cache` e os `__pycache__` de add-ons/extensões em `%APPDATA%\Blender Foundation\Blender\<versão>`. Apagados de vez; o Blender recria. Com o Blender aberto, o que estiver em uso é pulado.
  - **Unreal: lixo dos projetos** – procura pastas com `.uproject` nas pastas de projetos e limpa só: `DerivedDataCache`, `.vs` e, dentro de `Saved`, `Autosaves`, `Collections`, `Cooked`, `Crashes`, `Logs`, `MaterialStats`, `MaterialStatsDebug`, `Shaders`, `StagedBuilds` e `Temp`. Em projeto **só de Blueprint** limpa também `Binaries` e `Intermediate`; em projeto **C++** (com `Source`, no projeto ou num plugin) essas duas ficam, porque recompilar pede Visual Studio. Nunca toca em `Config`, `Content`, `Plugins`, `Source`, `Build`, `Saved\Config`, no `.uproject` nem na instalação da engine. Com a Unreal aberta, não mexe em nada.
  - **Unreal: cache de shaders** (fora da escolha padrão) – `%LOCALAPPDATA%\UnrealEngine\Common\Zen\Data` (UE 5.4+) e `...\Common\DerivedDataCache`. Libera muito espaço, mas a próxima abertura de cada projeto recompila os shaders e pode demorar bastante. Fecha o `zenserver` antes; com a Unreal aberta, não limpa.
- **Temporários** – Temp do usuário e do Windows, apagados de vez. Em uso ou com menos de 1 hora ficam.
- **Prefetch** – só `*.pf`. Pode deixar a próxima abertura dos programas um pouco mais lenta.
- **Esvaziar Lixeira** (desligado) – só itens com mais de 7 dias, e antes do resto.

O selo **sistema** indica que parte da tarefa precisa do `Instalar.bat`. Sem ele, essa parte é pulada com aviso, sem pedir administrador. Itens da Área de Trabalho pública vão para `C:\Program Files\ArrumaPC\quarentena` por 30 dias.

**Liberado agora** = apagado de vez. **Foi para a Lixeira** só libera espaço quando ela for esvaziada. O que não cabe na Lixeira é pulado (o Windows apagaria de vez).

## 5. Limpeza Intensa (gaveta da esquerda) ⚠

Não tem Lixeira e não volta. Sempre mostra o que será apagado e pergunta se você tem certeza (Sim ou Não).

- **Navegadores** – Chrome, Edge, Firefox, Brave e Opera **do usuário atual**: contas, senhas, cookies, histórico e extensões. Fecha os navegadores abertos.
- **Todos os projetos do disco** – pede **administrador** e abre uma janela com todos os projetos de todos os discos e usuários. Os projetos aparecem **enquanto a busca acontece**; depois o tamanho e o último uso de cada um vão sendo medidos ("calculando…"). Já dá para pesquisar e marcar durante a busca; **só projetos já medidos** entram na exclusão. O botão de pasta em cada linha abre o projeto no Explorer (pasta de outro usuário pode pedir permissão do Windows). Filtre por tipo, procure, ordene clicando no título da coluna e marque. Antes de apagar, mostra quais programas serão fechados (trabalho não salvo se perde). Pastas do Windows, Program Files, AppData, SDKs, emuladores e jogos nunca entram na busca.

## 6. Apps (gaveta da direita)

Marque e clique em **Desinstalar**. Apps do PC inteiro pedem administrador uma vez por lote. Com 🔒 = protegidos (`apps.protegidos`) ou sem desinstalador.

## 7. Manutenção (faixa de baixo)

- **Drivers** – mostra o hardware e procura no Windows Update; você marca e a tarefa do sistema instala. Há um botão para o site oficial da placa de vídeo. Drivers da lista `driversBloqueados` aparecem com 🔒 e não podem ser marcados (e, mesmo se pedirem, não são instalados).
- **Reparar Windows** – *Rápido* (segundos; fecha as pastas abertas) para quando Win+E, Ctrl+Z etc. param. *Profundo* (15 a 40 min): DISM e SFC.
- **Atualizar app** – pelo GitHub ou por `.zip`. Preserva `config.json` e `logs\`, guarda a versão atual em `backup\` e restaura sozinho se algo falhar.

### Publicar uma versão no GitHub

1. Aumente o número em `version.json` (ex.: `1.3.0`).
2. Dentro da pasta do ArrumaPC, gere o pacote e o código de conferência (PowerShell):

```powershell
Compress-Archive -Path ArrumaPC.bat, ArrumaPC.ps1, Atualizador.ps1, Instalar.bat, Desinstalar.bat, README.md, config.json, version.json, modulos, ajuda -DestinationPath ArrumaPC.zip -Force
(Get-FileHash ArrumaPC.zip -Algorithm SHA256).Hash | Set-Content ArrumaPC.zip.sha256
```

3. No GitHub: **Releases → New release**, tag `v1.3.0` (igual ao `version.json`), escreva o que mudou e anexe os dois arquivos.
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
| `cachesFerramentas` | Só pastas dentro do perfil com "cache" no nome. Aceita `*` em qualquer parte do caminho |
| `cachesBlender` | Pastas extras de cache do Blender (as padrão já vêm no código). Mesmas regras de segurança |
| `driversBloqueados` | Drivers que nunca são oferecidos: `{ "nome": "*Wacom*", "motivo": "…" }` (o nome aceita `*`) |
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
6. **Procurar projetos**: veja a lista aparecer enquanto procura, pesquise durante a busca, abra uma pasta pelo botão e apague só um projeto de teste.
7. Drivers → **Procurar atualizações**. Reparar → **Rápido**.
8. Ligue **Caches**, clique em **Escolher**, marque tudo e clique em **Simular** (com Blender e Unreal fechados). Confira no log o que seria apagado.
9. Clique no **?** e confira o guia com as imagens.
10. `/auto` pelo Veyon só nesse PC. Depois nos outros.

## 10. Desinstalar

`Desinstalar.bat` (pendrive) remove a tarefa, o atalho e as pastas. Se a quarentena tiver arquivos, ela é mantida.

## 11. Configurações (⚙ na barra superior)

Vale só neste PC e continua depois de atualizar: fica em `config.local.json` (em `C:\Program Files\ArrumaPC`), que o `Instalar.bat` e as atualizações não trocam. **Salvar pede administrador**; feche e abra o app para usar o que mudou. Um `config.local.json` na pasta do pendrive é copiado só para PCs que ainda não têm o seu.

- **Geral** – prazos, exclusões, tarefas do `/auto`, repositório do GitHub e atualização automática.
- **Área de trabalho** – atalhos (apps instalados ou `.exe`), ordem e modo: **Padrão** (atalhos à esquerda, projetos no canto), **Simples** (em ordem, com "Organizar automaticamente") ou **Livre** (célula exata). Usado pela tarefa "Área de Trabalho".
- **Wallpaper** – "Aplicar só para mim" não pede administrador. "Salvar no PC" copia para `wallpapers\` e pode **fixar para todos** (PersonalizationCSP). A Microsoft só garante a fixação no Enterprise, LTSC e Education. O `/auto` reaplica se a opção estiver ligada.
- **PC e usuários** – renomear o PC (vale após reiniciar; atualize a lista do Veyon) e restaurar a caixa do netplwiz. O ArrumaPC não pede nem guarda senhas.
- **Logs do sistema** – erros dos últimos 7 ou 30 dias explicados, dumps e relatório `.txt`.
- **Atalho de teclado** – padrão `Ctrl+Alt+L` (amarelo de propósito: no Android Studio ele também é "formatar código"). ● verde = livre, amarelo = conflita com programa do laboratório (lista `atalhosConhecidos` no `config.json`), vermelho = em uso no Windows. Atalhos de Android Studio, IntelliJ e Chrome foram conferidos nas páginas oficiais; Adobe, Unity e Blender são os mais comuns, sem conferência.

**Segurança:** nada daqui usa a tarefa do SYSTEM, porque qualquer aluno pode dispará-la. O que muda o PC inteiro abre um processo de administrador (UAC), que valida tudo e confirma de novo.

**Atualização automática:** a tarefa `ArrumaPC-Atualizar` consulta o GitHub uma vez por dia, em hora sorteada, e só atualiza com o app fechado. Registro em `C:\Program Files\ArrumaPC\estado\atualizacao.log`.

## 12. Próximos passos (ainda não feitos)

- **Modo simples** com 3 opções grandes (Arrumação rápida, Arrumação completa, Fim do semestre) e **modo avançado** só para o professor.
- **Tutorial guiado** com a janela desfocada destacando cada parte.
- **Linguagem mais simples**: "Simular" → "Ver o que vai ser apagado", etiquetas Lixeira/apaga de vez em cada opção, log resumido com detalhes escondidos.
- **Instalador com escolha de componentes** (estilo Veyon), incluindo o driver Wacom 6.4.3-1.
