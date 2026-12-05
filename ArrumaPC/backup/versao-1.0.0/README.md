# Arruma PC 🧹

Arruma os PCs do laboratório: limpa a Área de Trabalho, Downloads, Documentos e temporários, recria os atalhos e mostra **quanto foi limpo**.

> **Cuidado com o seu próprio PC.** O ArrumaPC limpa a Área de Trabalho da conta em que roda. Não dispare o `/auto` no PC do professor sem simular antes.

## 1. Instalar pelo pendrive

1. Espete o pendrive e abra a pasta `Claudes\ArrumaPC`.
2. Dê dois cliques em `Instalar.bat` e aceite a janela do administrador (só desta vez).
3. Confira os quatro `[ok]` na tela.

O que ele instala:

| Onde | O quê |
|---|---|
| `C:\Users\Public\ArrumaPC` | O programa que você e os alunos abrem. Os alunos só escrevem em `logs\`. |
| `C:\Program Files\ArrumaPC` | Cópia protegida. É **esta** que a tarefa do sistema executa. |
| Agendador de Tarefas | `ArrumaPC-Sistema` e `ArrumaPC-Sistema-Simular` |
| Menu Iniciar | `Arruma PC`, com `Ctrl+Alt+L` (só **abre** a janela; não limpa sozinho) |

Instale sempre pelo pendrive ou por `C:\Program Files\ArrumaPC`. A pasta Pública pode ser alterada por alunos, então o instalador se recusa a rodar de lá.

## 2. Instalar pelo Veyon

O Veyon executa na conta do aluno logado, que não é administrador. Por isso a instalação **mostra o pedido de administrador uma vez em cada PC**:

1. Coloque a pasta `ArrumaPC` num compartilhamento da rede (ex.: `\\PROFESSOR\ArrumaPC`) que os PCs consigam ler.
2. No Veyon, selecione os PCs → **Executar programa** → `"\\PROFESSOR\ArrumaPC\Instalar.bat"`
3. Em cada PC, use o **Controle remoto** do Veyon para aceitar o pedido de administrador. Se o Veyon não mostrar essa janela, faça pelo pendrive.

Depois disso, nenhum outro uso pede administrador.

## 3. Usar pelo Veyon

Selecione os PCs → **Executar programa** → cole (com as aspas):

```
"C:\Users\Public\ArrumaPC\ArrumaPC.bat" /auto
```

| Comando | O que faz |
|---|---|
| *(nada)* | Abre a janela |
| `/auto` | Arruma sem perguntar, com janelinha de progresso e resumo que fecha em 10 s |
| `/silencioso` | Igual, sem janela nenhuma (só log) |
| `/simular` | Só mostra o que faria. **Não altera nada** (grava apenas o log) |

Os logs ficam em `C:\Users\Public\ArrumaPC\logs`, um por execução. Se essa pasta não aceitar escrita, vão para `%LOCALAPPDATA%\ArrumaPC\logs`.

## 4. O que cada tarefa faz

- **Área de Trabalho** – manda tudo para a Lixeira, menos os atalhos da lista e os **projetos usados nos últimos 90 dias**, que ficam agrupados no canto direito. À esquerda: Lixeira → Google Chrome → Unity Hub. Os ícones são posicionados pela própria API do Windows, sem reiniciar o Explorer. "Organizar ícones automaticamente" fica desligado, senão o Windows não deixa usar o canto.
- **Downloads e Documentos** – arquivos sem uso há mais de 90 dias. "Uso" é a data mais recente entre gravação, acesso e criação (assim um arquivo antigo copiado ontem não é apagado).
- **Projetos** – a pasta inteira é uma unidade: só sai se **nenhum** arquivo dela foi usado. Vale para Unity, Git/Hg/SVN, Visual Studio, VS Code, JetBrains, Android/Gradle, Maven, Unreal, Godot, Node, Python, CMake, Flutter, Premiere e After Effects.
- **Temporários** – `%TEMP%`, apagado **de vez**. Arquivos em uso ou com menos de 1 hora ficam.
- **Sistema** – `Windows\Temp`, Prefetch (só `*.pf`) e a Área de Trabalho pública.
  - Os itens da área pública vão para `C:\Program Files\ArrumaPC\quarentena` por 30 dias, porque a Lixeira do SYSTEM não aparece para ninguém.
  - Sem o `Instalar.bat`, esta parte é pulada com aviso, sem pedir administrador. Nesse caso podem aparecer ícones repetidos (o seu e o público).
- **Esvaziar Lixeira** (desligado) – apaga de vez só o que está lá há mais de 7 dias, e **antes** da limpeza.

**Prefetch:** limpar pode deixar a próxima abertura dos programas um pouco mais lenta. Para desligar: `"prefetch": false`.

### "Quanto foi limpo"

- **Liberado no disco agora** – apagado de vez.
- **Foi para a Lixeira** – só libera espaço quando ela for esvaziada.

### O que é pulado de propósito

- Item que não cabe na Lixeira, com nome longo demais ou em disco sem Lixeira: o Windows apagaria de vez, então ele fica.
- Arquivos em uso, atalhos de pasta (junctions), arquivos do sistema e `desktop.ini`.

## 5. Mudar as configurações

Edite o `config.json` **do pendrive** e rode o `Instalar.bat` de novo em cada PC. Use sempre barras duplas (`C:\\Pasta`). Se houver erro de digitação, o ArrumaPC avisa e não limpa nada.

| Opção | Para quê |
|---|---|
| `diasInatividade` | Dias sem uso (90) |
| `considerarUltimoAcesso` | Antivírus e indexador podem "tocar" nos arquivos e fazê-los parecer recentes. Se quase nada for limpo em Downloads/Documentos, mude para `false` |
| `usarLixeira` | `false` = apagar de vez |
| `tarefasAuto` | O que roda no `/auto` |
| `areaDeTrabalho.atalhos` | Atalhos, na ordem de cima para baixo |
| `areaDeTrabalho.cantoDosProjetos` | `superior-direito` ou `inferior-direito` |
| `areaDeTrabalho.exclusoes` | Nomes que nunca saem da Área de Trabalho |
| `pastasLimpar` | Pastas da limpeza por idade |
| `exclusoes` | Nunca tocar: um nome (`Adobe`, `Visual*`) ou um caminho completo |
| `temporarios.idadeMinimaHoras` | Protege temporários recentes (0 = apaga todos) |
| `sistema.*` | Área pública, Windows\Temp, Prefetch, dias de quarentena |
| `lixeira.diasParaEsvaziar` | 0 = esvazia tudo |
| `teclaDeAtalho` | Ex.: `Ctrl+Alt+L` |
| `diasRetencaoLogs` | 30 |
| `apps.mostrarMenu` | Mostrar a alça Apps |
| `apps.protegidos` | Apps que não podem ser desinstalados (aceita `*`) |

## 6. Testar primeiro num PC só

1. Antes de instalar: `ArrumaPC.bat /simular` na conta Lab A. Leia o log com calma.
2. Rode o `Instalar.bat` e repita o `/simular`: agora a parte do sistema aparece.
3. Aperte `Ctrl+Alt+L` e use **Simular** na janela.
4. Crie um projeto Unity de teste e uns arquivos na Área de Trabalho; clique em **Arrumar agora**. Confira a Lixeira, os ícones e o canto dos projetos.
5. Pelo Veyon, `/auto` só nesse PC. Depois nos outros.

## 7. Menu de apps (desinstalar programas)

Na borda direita da janela há uma alça **Apps**. Clique e a janela se estica com a lista de todos os apps do PC; clique de novo e ela recolhe.

1. Procure (ou ordene por tamanho) e marque os apps.
2. Clique em **Desinstalar** e confirme. Não dá para desfazer.
3. No fim aparece o que saiu, o que não saiu e o tamanho aproximado liberado.

- **PC inteiro (admin)** – o Windows pede administrador **uma vez para o lote**. Uma janela de administrador mostra a lista e pede a confirmação. Aluno sem a senha não passa daqui.
- **Só deste usuário** e apps da **Loja** – saem sem administrador.
- **Abre janela** – o app não tem modo automático: siga o desinstalador dele.
- **🔒** – protegido (Veyon, LanSchool, Edge, drivers, Visual C++, .NET…) ou com o desinstalador ausente no PC. A lista fica em `apps.protegidos` no config.
- Um PC de cada vez: o menu **não** roda pelo `/auto`. O ArrumaPC nunca reinicia o PC sozinho.
- Para esconder o menu: `"apps": { "mostrarMenu": false }`. Isso só esconde a alça; o Windows continua deixando o aluno remover apps da própria conta.

## 8. Desinstalar o ArrumaPC

`Desinstalar.bat` (pelo pendrive) remove tarefas, atalho e pastas. Se a quarentena tiver arquivos, ela é mantida e o caminho aparece na tela.
