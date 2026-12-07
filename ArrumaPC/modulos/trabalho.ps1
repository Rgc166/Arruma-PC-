# =====================================================================
#  TRABALHO (roda inline no /silencioso e num runspace separado na interface)
# =====================================================================
function Enter-Exclusivo([string]$Nome = 'Local\ArrumaPC-Trabalho') {
    # Só uma execução por vez nesta sessão. Só o TRABALHO trava: deixar a janela aberta não
    # impede um /auto vindo do Veyon.
    try { $script:Trava = New-Object Threading.Mutex($false, $Nome) } catch { $script:Trava = $null; return $false }   # em uso pela janela de admin
    $ok = $false
    try { $ok = $script:Trava.WaitOne(0) }
    catch { $ok = ($_.Exception.InnerException -is [Threading.AbandonedMutexException]) }   # dono anterior morreu: é nossa
    if (-not $ok) { $script:Trava.Dispose(); $script:Trava = $null }
    return $ok
}
function Exit-Exclusivo {
    if ($script:Trava) { try { $script:Trava.ReleaseMutex() } catch { }; $script:Trava.Dispose(); $script:Trava = $null }
}

function Invoke-Trabalho([string]$Etapa, $Tarefas, $Fila, $Sinal, $Plano, [bool]$Console) {
    # Arrumação. Etapa: simular | planejar | executar | tudo
    New-Contexto $Fila $Console $Sinal
    $fim = @{ Tipo = 'fim'; Etapa = $Etapa; Ok = $false; Plano = $null; Dados = $null; Resumo = $script:Ctx.Resumo; Log = ''; Erro = '' }
    try {
        Initialize-Nativo
        Initialize-Pastas
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        if (-not $Tarefas) { $Tarefas = $cfg.TarefasAuto }
        if (-not (Enter-Exclusivo)) { throw 'O ArrumaPC já está trabalhando neste PC. Espere terminar.' }
        Open-Log $(switch ($Etapa) { 'simular' { 'SIMULAÇÃO' } 'planejar' { 'verificação' } 'executar' { 'arrumação' } default { 'arrumação automática' } })
        $fim.Log = $script:Ctx.ArquivoLog
        if ($Etapa -ne 'executar') { $Plano = New-Plano $cfg $Tarefas }
        if ($Etapa -eq 'simular') { Show-Plano $Plano $cfg }
        if ($Etapa -eq 'executar' -or $Etapa -eq 'tudo') { Invoke-Plano $Plano $cfg $Tarefas }
        if ($Etapa -eq 'tudo' -and -not (Test-Cancelado)) { Invoke-WallpaperAuto $cfg }
        $fim.Plano = $Plano
        $fim.Ok = $true
    } catch {
        $fim.Erro = $_.Exception.Message
        if (-not $script:Ctx.Escritor) { Open-Log 'falha'; $fim.Log = $script:Ctx.ArquivoLog }
        Write-Registro "✖ $($_.Exception.Message)" 'erro'
    } finally {
        Exit-Exclusivo
        Close-Log
    }
    if ($Fila) { $Fila.Enqueue($fim) } else { return $fim }
}

# Etapas que só leem (não travam outras execuções nem criam log)
$script:EtapasLeves = @('navegadores-ver', 'drivers-listar', 'atualizar-verificar', 'teclas-lnk', 'atalhos-listar', 'eventos', 'ajustes-admin')

function Invoke-TrabalhoExtra([string]$Etapa, $Dados, $Fila, $Sinal, [bool]$Console) {
    # Limpeza Intensa e Manutenção
    New-Contexto $Fila $Console $Sinal
    $fim = @{ Tipo = 'fim'; Etapa = $Etapa; Ok = $false; Plano = $null; Dados = $null; Resumo = $script:Ctx.Resumo; Log = ''; Erro = '' }
    try {
        Initialize-Nativo
        Initialize-Pastas
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        if ($Etapa -notin $script:EtapasLeves) {
            # A janela de projetos é outro processo: quem espera por ela não pode segurar a trava
            if ($Etapa -ne 'projetos-abrir') {
                if (-not (Enter-Exclusivo)) { throw 'O ArrumaPC já está trabalhando neste PC. Espere terminar.' }
                Open-Log $Etapa
                $fim.Log = $script:Ctx.ArquivoLog
            }
        }
        switch ($Etapa) {
            'navegadores-ver'     { $fim.Dados = Get-Navegadores $cfg }
            'navegadores-limpar'  { $fim.Dados = Clear-Navegadores ([string[]]$Dados) $cfg }
            'projetos-abrir'      { Open-JanelaProjetos }
            'teclas-lnk'          { $fim.Dados = Get-TeclasLnk }
            'atalhos-listar'      { $fim.Dados = Get-AppsAtalho }
            'eventos'             { $fim.Dados = Get-ResumoEventos ([int]$Dados) }
            'ajustes-admin'       { $fim.Dados = Invoke-AjustesElevado ([string]$Dados) }
            'disco-buscar'        { $fim.Dados = Find-ProjetosDisco $cfg }
            'disco-processos'     { $fim.Dados = Get-ProcessosProjetos $Dados $cfg }
            'disco-apagar'        { $fim.Dados = Remove-ProjetosDisco $Dados.Projetos ([int[]]$Dados.Pids) $cfg }
            'drivers-listar'      { $fim.Dados = Get-Hardware }
            'drivers-buscar'      { Send-Progresso 'Procurando drivers no Windows Update (pode levar alguns minutos)…'; $fim.Dados = Get-DriversWU $cfg }
            'drivers-instalar'    {
                $s = Invoke-ParteSistema $cfg ([string[]]@('instalar-drivers')) $false ([string[]]$Dados) 7200
                if (-not $s) { throw 'A tarefa do sistema não instalou os drivers. Ela está instalada? (Instalar.bat)' }
                $fim.Dados = $s.'instalar-drivers'
            }
            'reparo-rapido'       { $fim.Dados = Invoke-ReparoRapido }
            'reparo-profundo'     {
                $s = Invoke-ParteSistema $cfg ([string[]]@('reparo-profundo')) $false @() 7200
                if (-not $s) { throw 'O reparo profundo precisa da tarefa do sistema (Instalar.bat) ou de administrador.' }
                $fim.Dados = $s.'reparo-profundo'
            }
            'atualizar-verificar' { $r = Get-ReleaseGitHub $cfg; $fim.Dados = @{ Nova = $r.Versao; Atual = (Get-VersaoLocal); Notas = $r.Notas } }
            'atualizar-github'    { $fim.Dados = Invoke-AtualizarGitHub $cfg }
            'atualizar-arquivo'   { $fim.Dados = Invoke-AtualizarArquivo ([string]$Dados) }
            'atualizar-comando'   { $fim.Dados = Invoke-AtualizarComando ([string]$Dados) $cfg; Write-Registro $fim.Dados }
            'navegadores-comando' {
                # Pela linha de comando só com a permissão explícita no config
                if (-not $cfg.NavegadoresCli) { throw 'Recusado: /navegadores está desligado no config (limpezaIntensa.permitirNavegadoresPorComando).' }
                $fim.Dados = Clear-Navegadores ([string[]]$cfg.Navegadores) $cfg
            }
            default { throw "Etapa desconhecida: $Etapa" }
        }
        $fim.Ok = $true
    } catch {
        $fim.Erro = $_.Exception.Message
        if (-not $script:Ctx.Escritor -and $Etapa -notin $script:EtapasLeves) { Open-Log "falha em $Etapa"; $fim.Log = $script:Ctx.ArquivoLog }
        Write-Registro "✖ $($_.Exception.Message)" 'erro'
    } finally {
        Exit-Exclusivo
        Close-Log
    }
    if ($Fila) { $Fila.Enqueue($fim) } else { return $fim }
}

function Start-Trabalho([string]$Etapa, $Tarefas, $Plano) {
    # Cria o runspace separado. A interface só lê a fila; nunca espera pelo trabalho.
    $fila = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'
    $sinal = [hashtable]::Synchronized(@{ Cancelar = $false })
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.ThreadOptions = 'ReuseThread'
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($Arquivo, $Etapa, $Tarefas, $Fila, $Sinal, $Plano)
            . $Arquivo /funcoes
            if ($Etapa -like 'apps-*') { Invoke-TrabalhoApps $Etapa $Tarefas $Fila $Sinal ([bool]$Plano) }
            elseif ($Etapa -in 'simular', 'planejar', 'executar', 'tudo') { Invoke-Trabalho $Etapa $Tarefas $Fila $Sinal $Plano $false }
            else { Invoke-TrabalhoExtra $Etapa $Tarefas $Fila $Sinal $false }
        }).AddArgument($script:ArquivoScript).AddArgument($Etapa).AddArgument($Tarefas).AddArgument($fila).AddArgument($sinal).AddArgument($Plano)
    return @{ PS = $ps; RS = $rs; Fila = $fila; Sinal = $sinal; Async = $ps.BeginInvoke(); Fim = $null; Etapa = $Etapa }
}

function Read-Trabalho($Trab, [scriptblock]$AoReceber) {
    # Chamado pelo relógio da interface (Dispatcher). Limite por volta para nunca congelar.
    $m = $null; $n = 0
    while ($n -lt 250 -and $Trab.Fila.TryDequeue([ref]$m)) {
        $n++
        if ($m.Tipo -eq 'fim') { $Trab.Fim = $m } else { & $AoReceber $m }
    }
    if (-not $Trab.Fim -and $Trab.Async.IsCompleted -and $Trab.Fila.IsEmpty) {
        # Morreu antes de avisar (ex.: erro ao carregar o script)
        $e = if ($Trab.PS.Streams.Error.Count) { "$($Trab.PS.Streams.Error[0])" } elseif ($Trab.PS.InvocationStateInfo.Reason) { $Trab.PS.InvocationStateInfo.Reason.Message } else { 'o trabalho parou sem avisar' }
        $Trab.Fim = @{ Tipo = 'fim'; Etapa = $Trab.Etapa; Ok = $false; Plano = $null; Dados = $null; Resumo = (New-Resumo); Log = ''; Erro = $e; Apps = $null; Resultados = @() }
    }
}
function Close-Trabalho($Trab) {
    try { $Trab.PS.Dispose(); $Trab.RS.Dispose() } catch { }
}
