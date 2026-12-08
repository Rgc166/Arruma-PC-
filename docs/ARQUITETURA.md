# Arquitetura do Arruma PC

Este documento apresenta o fluxo técnico da versão atualmente publicada no branch principal. Ele complementa o guia de uso em [ArrumaPC/README.md](../ArrumaPC/README.md).

## Visão geral

O Arruma PC é uma aplicação Windows baseada em Windows PowerShell 5.1, WPF e C# compilado em tempo de execução. O código é dividido em módulos PowerShell carregados por uma lista fixa no ponto de entrada.

```text
ArrumaPC.bat
    └── ArrumaPC.ps1
          ├── Inicialização e seleção do modo
          ├── Módulos PowerShell
          │     ├── Configuração e caminhos
          │     ├── Planejamento e projetos
          │     ├── Aplicativos e limpeza intensa
          │     ├── Manutenção e ajustes
          │     └── Interface, bandeja e instalação
          ├── Camada nativa C# (Win32 / Shell / Restart Manager)
          └── Trabalho em runspace separado
                    └── Comunicação com a interface por fila
```

## Módulos

| Arquivo | Responsabilidade |
|---|---|
| `nativo.ps1` | Define e compila a camada C#. Enumera, mede, confere, recicla, apaga e move arquivos usando APIs do Windows. Também contém estruturas usadas pela busca de projetos e pela interface. |
| `config.ps1` | Lê e valida `config.json` e `config.local.json`, aplica padrões, regras de projeto, exclusões e opções de execução. |
| `caminhos.ps1` | Resolve pastas conhecidas, caminhos do usuário e limites de segurança para raízes de limpeza. |
| `plano.ps1` | Monta a prévia das tarefas, executa o plano e consolida resultados e logs. |
| `projetos.ps1` | Detecta projetos, avalia inatividade e trata caches de ferramentas, Blender e Unreal. |
| `sistema.ps1` | Coordena ações que exigem a tarefa agendada privilegiada e processa pedidos permitidos. |
| `apps.ps1` | Enumera e desinstala aplicativos registrados e pacotes da Loja do Windows. |
| `intensa.ps1` | Trata limpeza de perfis de navegadores e busca/remoção seletiva de projetos nos discos. |
| `manutencao.ps1` | Consulta hardware e drivers, executa reparos do Windows e coordena atualizações do próprio Arruma PC. |
| `ajustes.ps1` | Implementa configurações locais, wallpaper, renomeação do computador, atalhos e operações relacionadas. |
| `trabalho.ps1` | Executa atividades em runspaces, envia eventos à interface e controla exclusão mútua dentro da sessão. |
| `bandeja.ps1` | Gerencia a presença do aplicativo na bandeja do sistema e janelas auxiliares. |
| `interface.ps1` | Constrói a janela principal e conecta as ações visuais ao motor de trabalho. |
| `janela-ajustes.ps1` | Constrói a janela de configurações e suas abas. |
| `instalar.ps1` | Instala, registra tarefas agendadas, configura permissões e remove componentes do programa. |

## Fluxo de uma arrumação

1. O ponto de entrada carrega os módulos previstos e interpreta o modo solicitado.
2. A configuração é lida e validada.
3. O planejador identifica os itens elegíveis e suas ações: Lixeira ou exclusão definitiva.
4. A simulação apresenta o que seria feito sem executar as alterações.
5. Na execução, cada item passa por verificações novamente, incluindo conferência de caminho, idade e exclusões.
6. O resultado é registrado em logs e enviado à interface para atualização do progresso.

A busca de projetos no disco tem um fluxo próprio: primeiro encontra os candidatos, depois mede tamanho e último uso em segundo plano. A interface impede a exclusão de itens que ainda não foram medidos.

## Fronteiras de privilégio

A instalação separa os arquivos utilizados no dia a dia da cópia protegida utilizada por operações administrativas. A tarefa agendada executada como SYSTEM recebe pedidos por um arquivo de comunicação e aceita nomes de ações de uma lista fechada; operações que não pertencem a esse caminho usam elevação explícita por UAC.

Essa separação é parte central do desenho e deve ser preservada. Ao alterar qualquer operação privilegiada:

- valide novamente os dados no processo elevado;
- não aceite caminhos ou comandos arbitrários vindos do processo de usuário;
- confira configuração, permissões e identidade do arquivo antes de agir;
- mantenha as listas de ações e identificadores permitidos restritas;
- teste o comportamento com contas padrão e administrador em sessões diferentes.

**Ponto de hardening:** as políticas configuráveis para algumas operações executadas pelo SYSTEM precisam ser revalidadas no próprio lado privilegiado, no momento da execução. Não basta confiar na seleção feita pela interface ou no processo de usuário. Esse item deve ser tratado antes de ampliar a implantação em laboratórios.

## Arquivos importantes

- `ArrumaPC.ps1`: inicialização e roteamento dos modos.
- `ArrumaPC.bat`: ponto de entrada utilizado por usuários e ferramentas de administração remota.
- `Instalar.bat` e `Desinstalar.bat`: wrappers com solicitação de elevação.
- `config.json`: configuração distribuída com o programa.
- `config.local.json`: preferências específicas de uma instalação; não deve ser versionado.
- `version.json`: versão interna utilizada pelo atualizador.
- `Atualizador.ps1`: validação de pacote, backup, cópia e restauração.

## Regras para alterações

1. Não renomeie arquivos ou módulos sem atualizar a lista fixa em `ArrumaPC.ps1`, o instalador, o atualizador e o processo de publicação.
2. Preserve os nomes e caminhos esperados pelo pacote de atualização.
3. Não modifique a estrutura do `config.json` sem manter compatibilidade com configurações anteriores ou documentar a migração.
4. Toda rotina de exclusão precisa de simulação, limites de caminho e teste com links/junctions.
5. Toda ação administrativa precisa ser validada novamente no lado privilegiado.
6. Teste primeiro em uma máquina isolada e com arquivos descartáveis.
