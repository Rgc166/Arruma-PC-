<div align="center">
  <img src="assets/arrumapc-banner.svg" alt="Arruma PC — manutenção inteligente para laboratórios" width="100%" />
  <p><strong>Manutenção e organização de computadores de laboratório, em um só lugar.</strong></p>
  <p>
    <a href="ArrumaPC/README.md">Documentação completa</a> ·
    <a href="https://github.com/Rgc166/Arruma-PC-/releases">Releases</a> ·
    <a href="docs/ARQUITETURA.md">Arquitetura</a> ·
    <a href="docs/PUBLICACAO.md">Publicar uma versão</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Windows-PowerShell%205.1-2675D8?logo=powershell&logoColor=white" alt="Windows PowerShell 5.1" />
    <img src="https://img.shields.io/badge/Arquitetura-x64-697586" alt="Arquitetura x64" />
    <img src="https://img.shields.io/github/v/release/Rgc166/Arruma-PC-" alt="Última release" />
    <img src="https://img.shields.io/github/issues/Rgc166/Arruma-PC-" alt="Issues abertas" />
  </p>
</div>

---

## O que é

O **Arruma PC** é uma ferramenta de administração e manutenção de computadores Windows, criada com foco em laboratórios escolares. Ela reúne rotinas de organização, limpeza seletiva, gerenciamento de aplicativos e manutenção do sistema em uma interface própria.

O projeto foi pensado para cenários com vários computadores e administração remota por ferramentas como o **Veyon**. As tarefas podem ser configuradas por computador e executadas manualmente ou em modo automatizado.

> **Atenção à Release v1.3.0:** a tag publicada aponta para um commit cujo `ArrumaPC/version.json` ainda informa `1.2.0`. O pacote ZIP anexado não foi inspecionado internamente nesta revisão. Antes de distribuir a v1.3.0 como atualização, confira a versão dentro do ZIP e alinhe o conteúdo com a tag. [Ver Release](https://github.com/Rgc166/Arruma-PC-/releases/tag/v1.3.0).

## Recursos

| Área | O que oferece |
|---|---|
| **Organização** | Organização da Área de Trabalho, atalhos e tratamento de arquivos antigos em Downloads e Documentos. |
| **Projetos** | Identificação de projetos de Unity, Android Studio, Unreal, Godot, Visual Studio, Blender, Adobe e outros formatos configurados. |
| **Caches** | Limpeza seletiva de caches de ferramentas, Blender e Unreal, com cuidados específicos por tipo. |
| **Limpeza intensa** | Limpeza de dados de navegadores e busca de projetos nos discos, com seleção explícita. |
| **Aplicativos** | Inventário e desinstalação de aplicativos instalados no usuário ou no computador. |
| **Manutenção** | Consulta de drivers pelo Windows Update e rotinas de reparo rápido e profundo do Windows. |
| **Administração** | Configurações locais, execução automatizada, integração com Veyon e tarefas agendadas. |
| **Atualização** | Atualização por GitHub ou arquivo ZIP, com cópia de segurança e tentativa de restauração em caso de falha. |

## Interface

O projeto já inclui imagens de ajuda que mostram partes do fluxo de uso:

<table>
  <tr>
    <td width="50%">
      <strong>Organização</strong><br />
      <img src="ArrumaPC/ajuda/01-arrumar.png" alt="Tela de organização do Arruma PC" width="100%" />
    </td>
    <td width="50%">
      <strong>Simulação</strong><br />
      <img src="ArrumaPC/ajuda/02-simular.png" alt="Tela de simulação do Arruma PC" width="100%" />
    </td>
  </tr>
  <tr>
    <td width="50%">
      <strong>Limpeza intensa</strong><br />
      <img src="ArrumaPC/ajuda/04-intensa.png" alt="Tela de limpeza intensa do Arruma PC" width="100%" />
    </td>
    <td width="50%">
      <strong>Configurações</strong><br />
      <img src="ArrumaPC/ajuda/05-configuracoes.png" alt="Tela de configurações do Arruma PC" width="100%" />
    </td>
  </tr>
</table>

## Instalação

1. Abra a página de [Releases](https://github.com/Rgc166/Arruma-PC-/releases).
2. Baixe o pacote `ArrumaPC.zip` de uma versão conferida.
3. Extraia a pasta do programa.
4. Execute `Instalar.bat` como administrador.
5. Confira as mensagens de conclusão antes de usar o programa.

A instalação cria uma cópia protegida em `Program Files\ArrumaPC`, prepara a pasta de uso e registra as tarefas agendadas necessárias. Para instruções detalhadas, consulte o [guia completo de instalação e uso](ArrumaPC/README.md).

**Importante:** não distribua uma Release enquanto a tag, o `version.json` do pacote e o checksum não tiverem sido conferidos. Consulte o [checklist de publicação](docs/PUBLICACAO.md).

## Segurança e cuidados

O Arruma PC executa operações que podem remover dados. Antes de utilizar em computadores reais, leia as regras de cada recurso e teste em uma máquina controlada.

- A simulação permite revisar o que uma rotina pretende fazer antes da execução.
- Projetos encontrados no disco pela Limpeza Intensa são excluídos definitivamente, sem passar pela Lixeira.
- A limpeza de navegadores pode remover contas, senhas, cookies, histórico e extensões dos perfis selecionados.
- Caches são removidos de forma definitiva e podem exigir que os programas os reconstruam.
- Algumas operações exigem administrador ou a tarefa de sistema instalada.
- Em ambiente escolar, valide as configurações e as exclusões antes de habilitar rotinas automáticas.

## Estrutura do repositório

```text
.
├── assets/                 # Identidade visual do repositório
├── docs/                   # Documentação complementar
└── ArrumaPC/
    ├── ArrumaPC.ps1        # Ponto de entrada
    ├── ArrumaPC.bat        # Inicializador
    ├── Instalar.bat        # Instalação
    ├── Desinstalar.bat     # Remoção
    ├── Atualizador.ps1     # Atualização e recuperação
    ├── config.json         # Configuração padrão
    ├── version.json        # Versão do programa
    ├── modulos/            # Módulos PowerShell e camada nativa
    ├── ajuda/              # Imagens do guia rápido
    ├── backup/             # Versões anteriores arquivadas
    └── publicar/           # Pacotes e checksums preparados
```

A documentação detalhada, incluindo comandos, opções, regras de limpeza e roteiro de testes, continua em **[ArrumaPC/README.md](ArrumaPC/README.md)**.

## Desenvolvimento

O programa utiliza Windows PowerShell 5.1, WPF e código C# compilado em tempo de execução com APIs nativas do Windows. A arquitetura e as responsabilidades dos módulos estão descritas em [docs/ARQUITETURA.md](docs/ARQUITETURA.md).

Correções e melhorias devem preservar os limites de segurança, a configuração existente e os caminhos utilizados pelo instalador e pelo atualizador.

## Sobre

- **Projeto:** Arruma PC
- **Repositório:** [Rgc166/Arruma-PC-](https://github.com/Rgc166/Arruma-PC-)
- **Autor:** [@Rgc166](https://github.com/Rgc166)
- **Idioma da documentação:** Português (Brasil)

---

<div align="center">
  <sub>Feito para tornar a manutenção de laboratórios mais organizada, previsível e fácil de administrar.</sub>
</div>
