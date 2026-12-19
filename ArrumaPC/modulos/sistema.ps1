# =====================================================================
#  PARTE DO SISTEMA (tarefa agendada ArrumaPC-Sistema, rodando como SYSTEM)
# =====================================================================
# Como funciona: o usuário escreve C:\ProgramData\ArrumaPC\pedido.json e dispara a tarefa.
# O pedido só pode ter NOMES de ações desta lista fechada (e, nos drivers, IDs do Windows Update).
# Nenhum caminho, comando ou script do pedido é usado. Apagar projetos de todos os usuários NÃO
# está aqui de propósito: qualquer aluno pode disparar a tarefa, então isso exige administrador (UAC).
$script:TarefaReal = 'ArrumaPC-Sistema'
$script:TarefaAntiga = 'ArrumaPC-Sistema-Simular'     # da versão 1.0; o instalador remove
$script:AcoesSistema = [ordered]@{
    'limpar-area-publica' = 'areaDeTrabalho'
    'limpar-temp-windows' = 'temporarios'
    'limpar-prefetch'     = 'prefetch'
    'instalar-drivers'    = ''
    'reparo-profundo'     = ''
    'atualizar-app'       = ''
}

function Get-AcoesDasTarefas($Cfg, $Tarefas) {
    $l = @()
    if ($Tarefas.areaDeTrabalho -and $Cfg.SisAreaPublica) { $l += 'limpar-area-publica' }
    if ($Tarefas.temporarios -and $Cfg.SisWindowsTemp) { $l += 'limpar-temp-windows' }
    if ($Tarefas.prefetch) { $l += 'limpar-prefetch' }
    return , ([string[]]$l)
}

function New-TotalSistema { return @{ itens = 0; liberados = [long]0; quarentena = [long]0; pulados = 0; mantidos = 0; erros = 0; ok = $true; texto = '' } }

function Invoke-AcaoLimpeza([string]$Acao, $Cfg, [bool]$Simular) {
    # As três limpezas do sistema. Alvos FIXOS no código.
    $tot = New-TotalSistema
    $win = [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Windows)
    switch ($Acao) {
        { $_ -in 'limpar-temp-windows', 'limpar-prefetch' } {
            $alvo = if ($Acao -eq 'limpar-prefetch') { "$win\Prefetch" } else { "$win\Temp" }
            $so = if ($Acao -eq 'limpar-prefetch') { '*.pf' } else { '' }
            $corte = if ($Acao -eq 'limpar-prefetch') { [DateTime]::MaxValue } else { [DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras) }
            $v = [ArrumaPC.Nativo]::Ver($alvo)
            $real = [ArrumaPC.Nativo]::CaminhoReal($alvo)
            if ($null -eq $v -or $v.EhLink -or $real -ine $alvo) { throw "$alvo não confere" }
            $x = Invoke-LimpezaPasta $script:AcoesSistema[$Acao] $real $corte $so $Simular
            $tot.itens = $x.Removidos; $tot.liberados = $x.Bytes; $tot.pulados = $x.Pulados
        }
        'limpar-area-publica' {
            $pub = $script:Pastas.AreaPublica
            $v = [ArrumaPC.Nativo]::Ver($pub)
            $real = [ArrumaPC.Nativo]::CaminhoReal($pub)
            if ($null -eq $v -or $v.EhLink -or $real -ine $pub) { throw 'a área pública não confere' }
            $antes = $script:Ctx.Resumo.Mantidos
            $itens = Get-PlanoArea $real $Cfg 'areaDeTrabalho' 'quarentena' $false
            $tot.mantidos = $script:Ctx.Resumo.Mantidos - $antes
            $q = Join-Path $script:Pastas.Protegida ('quarentena\{0:yyyy-MM-dd_HHmmss}' -f (Get-Date))
            foreach ($i in $itens) {
                if ($Simular) {
                    Write-Registro "Iria para a quarentena: $($i.Caminho)  [$(Format-Tamanho $i.Bytes)]"
                    $tot.itens++; $tot.quarentena += $i.Bytes; continue
                }
                if (-not $Cfg.UsarLixeira) {
                    $r = New-Object ArrumaPC.Limpeza
                    $ok = [ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($i.Caminho), $real, [DateTime]::MaxValue, $r, $false)
                    $tot.liberados += $r.Bytes
                } else {
                    [void][IO.Directory]::CreateDirectory($q)
                    $ok = [ArrumaPC.Nativo]::MoverVerificado($i.Caminho, $real, (Join-Path $q ([IO.Path]::GetFileName($i.Caminho))))
                    if ($ok) { $tot.quarentena += $i.Bytes }
                }
                if ($ok) { $tot.itens++; Write-Registro "Removido da área pública: $($i.Caminho)" }
                else { $tot.pulados++; Write-Registro "Pulado (em uso): $($i.Caminho)" }
            }
            $base = Join-Path $script:Pastas.Protegida 'quarentena'
            if (-not $Simular -and [IO.Directory]::Exists($base)) {
                foreach ($e in [ArrumaPC.Nativo]::Listar($base)) {
                    if ($e.EhPasta -and -not $e.EhLink -and $e.Criacao -lt [DateTime]::UtcNow.AddDays(-$Cfg.DiasQuarentena)) {
                        $r = New-Object ArrumaPC.Limpeza
                        [void][ArrumaPC.Nativo]::Apagar($e, $base, [DateTime]::MaxValue, $r, $false)
                        $tot.liberados += $r.Bytes
                        Write-Registro "Quarentena vencida apagada: $($e.Nome)"
                    }
                }
            }
        }
    }
    return $tot
}

function Invoke-AcoesSistema([string[]]$Acoes, $Ids, $Cfg, [bool]$Simular) {
    # Executa ações CONHECIDAS e devolve @{ acoes = @{nome=total}; linhas = @() }
    $anterior = $script:Ctx
    New-Contexto $null $false $null
    $script:Ctx.Linhas = New-Object Collections.ArrayList
    $script:Ctx.Progresso = $anterior.Progresso
    $script:Ctx.FilaExterna = $anterior.Fila
    $res = [ordered]@{}
    try {
        foreach ($a in $Acoes) {
            if ($a -notin $script:AcoesSistema.Keys) { Write-Registro 'Ação desconhecida ignorada.'; continue }
            # pedido.json é gravável por usuários comuns. Revalida no SYSTEM os limites
            # da configuração protegida, sem confiar no filtro feito pela interface.
            $habilitada = switch ($a) {
                'limpar-area-publica' { [bool]$Cfg.SisAreaPublica }
                'limpar-temp-windows' { [bool]$Cfg.SisWindowsTemp }
                'limpar-prefetch'     { [bool]$Cfg.TarefasAuto.prefetch }
                default               { $true }
            }
            if (-not $habilitada) {
                $t = New-TotalSistema; $t.ok = $false; $t.erros = 1; $t.texto = 'Ação desativada na configuração protegida.'
                $res[$a] = $t
                Write-Registro "Ação recusada pela configuração protegida: $a" 'erro'
                continue
            }
            try {
                switch ($a) {
                    'instalar-drivers' { $res[$a] = Install-DriversWU $Ids $Cfg }
                    'reparo-profundo'  { $res[$a] = Invoke-ReparoProfundo }
                    'atualizar-app'    { $res[$a] = Update-PeloGitHubProtegido $Cfg }
                    default            { $res[$a] = Invoke-AcaoLimpeza $a $Cfg $Simular }
                }
            } catch {
                $t = New-TotalSistema; $t.ok = $false; $t.erros = 1; $t.texto = $_.Exception.Message
                $res[$a] = $t
                Write-Registro "✖ ${a}: $($_.Exception.Message)" 'erro'
            }
        }
        $linhas = @($script:Ctx.Linhas)
    } finally { $script:Ctx = $anterior }
    return [pscustomobject]@{ acoes = [pscustomobject]$res; linhas = $linhas }
}

function Send-Progresso([string]$Texto, [int]$Pct = -1) {
    # Progresso das ações longas (reparo, drivers): vai para a tela e, no SYSTEM, para o arquivo de status
    if ($script:Ctx.Progresso) { & $script:Ctx.Progresso $Texto $Pct }
    # Nunca usar "$f = if (...) { fila }": o PowerShell desmonta a fila e devolve as mensagens dela
    $f = $script:Ctx.Fila
    if ($script:Ctx.FilaExterna) { $f = $script:Ctx.FilaExterna }
    if ($f) {
        $f.Enqueue(@{ Tipo = 'etapa'; Texto = $Texto })
        if ($Pct -ge 0) { $f.Enqueue(@{ Tipo = 'progresso'; Valor = $Pct; Maximo = 100 }) }
    }
}

# ---------- lado do usuário ----------
function Get-TarefaAgendada([string]$Nome) {
    # $null se não existir ou se este usuário não puder vê-la
    try {
        $s = New-Object -ComObject Schedule.Service
        $s.Connect()
        return $s.GetFolder('\').GetTask($Nome)
    } catch { return $null }
}

function Invoke-ParteSistema($Cfg, [string[]]$Acoes, [bool]$Simular, $Ids = @(), [int]$TempoMaximo = 0) {
    # Decide como rodar: direto (admin), pela tarefa agendada, ou pula avisando. Nunca pede UAC.
    # Devolve o objeto "acoes" ou $null.
    if (-not $Acoes -or $Acoes.Count -eq 0) { return $null }
    if (-not $TempoMaximo) { $TempoMaximo = $Cfg.TempoMaximo }
    if (Test-Admin) {
        $s = Invoke-AcoesSistema $Acoes $Ids $Cfg $Simular
    } else {
        $tarefa = Get-TarefaAgendada $script:TarefaReal
        if ($null -eq $tarefa -or -not [IO.File]::Exists($script:Pastas.Pedido)) {
            Add-Aviso 'A tarefa do sistema não está instalada neste PC (rode o Instalar.bat). Pulei essa parte.'
            return $null
        }
        $id = [guid]::NewGuid().ToString()
        $pedido = [ordered]@{ id = $id; acoes = @($Acoes); simular = $Simular; ids = @($Ids) } | ConvertTo-Json -Compress
        $by = (New-Object Text.UTF8Encoding($false)).GetBytes($pedido)
        $arq = Join-Path $script:Pastas.Protegida "estado\$id.json"
        $inicio = Get-Date; $enviado = $null; $s = $null; $ultimo = ''
        while (((Get-Date) - $inicio).TotalSeconds -lt $TempoMaximo) {
            if (Test-Cancelado) { Write-Registro 'Parei de esperar a tarefa do sistema.'; return $null }
            # Se a tarefa está ocupada com outro pedido, espera a vez e só então escreve o nosso
            $estado = 0; try { $estado = $tarefa.State } catch { }
            $nosso = [IO.File]::Exists($arq)
            if (-not $nosso -and $estado -ne 4 -and $estado -ne 2 -and (-not $enviado -or ((Get-Date) - $enviado).TotalSeconds -gt 15)) {
                try {
                    $f = New-Object IO.FileStream($script:Pastas.Pedido, 'Open', 'Write', 'Read')
                    try { $f.SetLength(0); $f.Write($by, 0, $by.Length) } finally { $f.Close() }
                    [void]$tarefa.Run($null)
                    $enviado = Get-Date
                } catch { Start-Sleep -Milliseconds 700 }
            }
            Start-Sleep -Milliseconds 500
            if (-not [IO.File]::Exists($arq)) { continue }
            try { $x = [IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { continue }
            if ($x.terminou) { $s = $x; break }
            if ($x.texto -and $x.texto -ne $ultimo) { $ultimo = $x.texto; Send-Progresso $x.texto ([int]$x.pct) }
        }
        if ($null -eq $s) { Add-Aviso 'A tarefa do sistema não respondeu a tempo. Segui sem ela.'; return $null }
        if ($s.falha) { Add-Aviso "A tarefa do sistema falhou: $($s.falha)"; return $null }
    }
    foreach ($l in @($s.linhas)) { if ($l) { Write-Registro "[sistema] $l" } }
    foreach ($a in $s.acoes.PSObject.Properties) {
        $v = $a.Value; $tarefaDona = $script:AcoesSistema[$a.Name]
        if (-not $Simular -and $tarefaDona) {
            if ($v.itens -or $v.liberados) { Add-Limpo $tarefaDona ([int]$v.itens) ([long]$v.liberados) 'liberado' }
            if ($v.quarentena) { Add-Limpo $tarefaDona 0 ([long]$v.quarentena) 'quarentena' }
            $script:Ctx.Resumo.Pulados += [int]$v.pulados
        }
        $script:Ctx.Resumo.Erros += [int]$v.erros
        $script:Ctx.Resumo.Mantidos += $(if ($Simular) { [int]$v.mantidos } else { 0 })
    }
    return $s.acoes
}

# ---------- lado do SYSTEM ----------
function Read-Pedido([string]$Arquivo) {
    # Lê e VALIDA o pedido. Tudo que não for exatamente o esperado é descartado.
    $txt = [ArrumaPC.Nativo]::LerVerificado($Arquivo, 16384)
    if (-not $txt) { throw 'pedido ausente, grande demais ou não confere' }
    try { $j = $txt | ConvertFrom-Json } catch { throw 'pedido ilegível' }
    $g = [guid]::Empty
    if (-not [guid]::TryParseExact([string]$j.id, 'D', [ref]$g)) { throw 'pedido sem identificador válido' }
    $acoes = @(); $fora = 0
    foreach ($a in @($j.acoes)) { if ($a -is [string] -and $a -cin $script:AcoesSistema.Keys) { if ($a -notin $acoes) { $acoes += $a } } else { $fora++ } }
    $ids = @()
    foreach ($i in @($j.ids) | Select-Object -First 200) { $x = [guid]::Empty; if ([guid]::TryParseExact([string]$i, 'D', [ref]$x)) { $ids += $x.ToString() } }
    return @{ Id = $g.ToString(); Acoes = [string[]]$acoes; Ignoradas = $fora; Ids = [string[]]$ids; Simular = ($j.simular -is [bool] -and $j.simular) }
}

function Write-Estado([string]$Arquivo, $Objeto) {
    $utf8 = New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText("$Arquivo.novo", ($Objeto | ConvertTo-Json -Depth 6), $utf8)
    for ($i = 0; $i -lt 10; $i++) {
        try {
            if ([IO.File]::Exists($Arquivo)) { [IO.File]::Replace("$Arquivo.novo", $Arquivo, [NullString]::Value) } else { [IO.File]::Move("$Arquivo.novo", $Arquivo) }
            return
        } catch { Start-Sleep -Milliseconds 150 }      # a interface pode estar lendo neste instante
    }
}

function Invoke-ModoSistema {
    # Ponto de entrada da tarefa agendada
    if (-not (Test-Admin)) { exit 5 }
    $estado = Join-Path (Join-Path $env:ProgramFiles 'ArrumaPC') 'estado'
    $tmp = Join-Path $estado 'tmp'
    [void][IO.Directory]::CreateDirectory($tmp)
    # O compilador do .NET usa TEMP: aponta para uma pasta onde aluno não escreve
    $env:TEMP = $tmp; $env:TMP = $tmp
    Initialize-Nativo
    Initialize-Pastas
    New-Contexto $null $false $null
    foreach ($f in [IO.Directory]::GetFiles($estado, '*.json')) { if ([IO.File]::GetLastWriteTime($f) -lt (Get-Date).AddDays(-2)) { try { [IO.File]::Delete($f) } catch { } } }
    try { $script:PedidoAtual = Read-Pedido $script:Pastas.Pedido }
    catch { [IO.File]::AppendAllText((Join-Path $estado 'recusados.log'), "$(Get-Date -Format s) $($_.Exception.Message)`r`n"); exit 4 }
    $p = $script:PedidoAtual
    $script:ArquivoEstado = Join-Path $estado "$($p.Id).json"
    if ([IO.File]::Exists($script:ArquivoEstado)) { exit 0 }      # pedido repetido
    Write-Estado $script:ArquivoEstado @{ terminou = $false; texto = ''; pct = -1 }
    if ($p.Ignoradas) { [IO.File]::AppendAllText((Join-Path $estado 'recusados.log'), "$(Get-Date -Format s) pedido $($p.Id): $($p.Ignoradas) ação(ões) desconhecida(s) ignorada(s)`r`n") }
    $script:Ctx.Progresso = { param($t, $n) Write-Estado $script:ArquivoEstado @{ terminou = $false; texto = $t; pct = $n } }
    try {
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        $r = Invoke-AcoesSistema $p.Acoes $p.Ids $cfg $p.Simular
        Write-Estado $script:ArquivoEstado @{ terminou = $true; acoes = $r.acoes; linhas = $r.linhas }
    } catch {
        Write-Estado $script:ArquivoEstado @{ terminou = $true; falha = $_.Exception.Message; linhas = @() }
    }
}
