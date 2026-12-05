<#
    ArrumaPC - arrumação e manutenção de PCs de laboratório escolar
    Windows PowerShell 5.1 + .NET/WPF nativos. Salvar sempre em UTF-8 COM BOM.

    Modos:  (nada) interface | /auto | /simular | /silencioso | /navegadores | /atualizar [zip]
    Internos: /sistema (tarefa agendada), /instalar, /desinstalar, /apps-admin, /projetos-admin,
              /config e /config-admin (Configurações), /atualizar-sistema (tarefa diária),
              (janelas de administrador), /funcoes (só carrega as funções; usado pelo runspace)

    Ideia central: primeiro New-Plano monta a LISTA do que seria feito (sem mexer em nada);
    depois Invoke-Plano executa a lista, conferindo cada item de novo antes de mexer.
#>
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Argumentos)

$ErrorActionPreference = 'Stop'
$script:PastaScript = $PSScriptRoot
$script:ArquivoScript = $PSCommandPath

# Lista FIXA de módulos: nada além disso é carregado da pasta
$script:Modulos = 'nativo', 'config', 'caminhos', 'plano', 'projetos', 'sistema', 'apps', 'intensa', 'manutencao', 'ajustes', 'trabalho', 'bandeja', 'interface', 'janela-ajustes', 'instalar'
foreach ($m in $script:Modulos) { . (Join-Path $PSScriptRoot "modulos\$m.ps1") }

$modo = ''; $resto = @()
foreach ($a in @($Argumentos)) { if (-not $modo -and $a -match '^[/-]') { $modo = $a.Substring(1).ToLowerInvariant() } elseif ($modo) { $resto += $a } }
if ($modo -eq 'funcoes') { return }

try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false) } catch { }

function Show-ErroFatal([string]$Texto) {
    Add-Type -AssemblyName PresentationFramework
    [void][Windows.MessageBox]::Show($Texto, 'Arruma PC', 'OK', 'Warning')
    exit 1
}

switch ($modo) {
    '' {
        try {
            # Uma janela por sessão. Abrir de novo traz a que já existe (mesmo escondida na bandeja).
            $script:Unica = New-Object Threading.Mutex($false, 'Local\ArrumaPC-Interface')
            $primeira = $true
            try { $primeira = $script:Unica.WaitOne(0) } catch { }
            $script:Chamado = New-Object Threading.EventWaitHandle($false, 'AutoReset', 'Local\ArrumaPC-Mostrar')
            if (-not $primeira) { [void]$script:Chamado.Set(); exit 0 }
            Show-Interface
            try { $script:Unica.ReleaseMutex() } catch { }
        } catch { Show-ErroFatal $_.Exception.Message }
    }
    'auto' { Show-Auto }
    'apps-admin' {
        # Janela de administrador: só recebe identificadores de apps do HKLM e confirma de novo
        try {
            if (-not (Test-Admin)) { throw 'Esta janela precisa de administrador.' }
            Show-Interface $true (ConvertFrom-IdsApps $Argumentos)
        } catch { Show-ErroFatal $_.Exception.Message }
    }
    'projetos-admin' {
        # Janela "Projetos no disco". Não tem versão por linha de comando: só apaga com seleção e confirmação.
        try {
            if (-not (Test-Admin)) { throw 'Esta janela precisa de administrador.' }
            Show-JanelaProjetos
        } catch { Show-ErroFatal $_.Exception.Message }
    }
    'config' {
        # Uma janela de Configurações por vez
        try {
            $script:UnicaConfig = New-Object Threading.Mutex($false, 'Local\ArrumaPC-Config')
            $livre = $true
            try { $livre = $script:UnicaConfig.WaitOne(0) } catch { }
            if (-not $livre) { exit 0 }
            Show-JanelaAjustes
        } catch { Show-ErroFatal $_.Exception.Message }
    }
    'config-admin' { Invoke-ModoConfigAdmin ([string]$resto[0]) }
    'atualizar-sistema' { Invoke-AtualizacaoAutomatica }
    'silencioso' { $f = Invoke-Trabalho 'tudo' $null $null $null $null $false; if (-not $f.Ok) { exit 1 } }
    'simular' { $f = Invoke-Trabalho 'simular' $null $null $null $null $true; Write-Host "`nLog: $($f.Log)"; if (-not $f.Ok) { exit 1 } }
    'navegadores' { $f = Invoke-TrabalhoExtra 'navegadores-comando' $null $null $null $true; if (-not $f.Ok) { exit 1 } }
    'atualizar' { $f = Invoke-TrabalhoExtra 'atualizar-comando' ($resto -join ' ') $null $null $true; if (-not $f.Ok) { exit 1 } }
    'sistema' { Invoke-ModoSistema }
    { $_ -in 'instalar', 'desinstalar' } {
        try { if ($modo -eq 'instalar') { Install-ArrumaPC } else { Uninstall-ArrumaPC } }
        catch { Write-Host "`n  ERRO: $($_.Exception.Message)`n" -ForegroundColor Red; exit 1 }
    }
    default {
        Write-Host 'Uso: ArrumaPC.bat             abre a interface'
        Write-Host '     ArrumaPC.bat /auto        arruma sozinho (Veyon), com janelinha de progresso'
        Write-Host '     ArrumaPC.bat /silencioso  arruma sozinho, sem janela'
        Write-Host '     ArrumaPC.bat /simular     só mostra o que faria'
        Write-Host '     ArrumaPC.bat /navegadores limpa os navegadores (precisa de permissão no config)'
        Write-Host '     ArrumaPC.bat /atualizar [zip]  atualiza o app'
        if ($modo -notin 'ajuda', '?') { exit 2 }
    }
}
