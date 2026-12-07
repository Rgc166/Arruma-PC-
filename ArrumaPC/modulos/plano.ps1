# =====================================================================
#  LOG, PROGRESSO E CONTADORES
# =====================================================================
$script:NomesTarefas = [ordered]@{
    areaDeTrabalho       = 'Área de Trabalho'
    downloadsEDocumentos = 'Downloads e Documentos'
    projetosAntigos      = 'Projetos antigos'
    cachesFerramentas    = 'Caches de ferramentas'
    cachesBlender        = 'Caches do Blender'
    lixoUnreal           = 'Lixo dos projetos Unreal'
    cacheUnreal          = 'Cache de shaders da Unreal'
    temporarios          = 'Arquivos temporários'
    prefetch             = 'Prefetch'
    esvaziarLixeira      = 'Esvaziar Lixeira'
}

function Format-Tamanho([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($Bytes / 1KB))
}

function New-Resumo {
    $r = [hashtable]::Synchronized(@{
            Removidos = 0; BytesLiberados = [long]0; BytesLixeira = [long]0; BytesQuarentena = [long]0
            Pulados = 0; Mantidos = 0; Erros = 0; PastasVazias = 0
            Atalhos = (New-Object Collections.ArrayList); Avisos = (New-Object Collections.ArrayList); PorTarefa = @{}
        })
    foreach ($t in $script:NomesTarefas.Keys) { $r.PorTarefa[$t] = @{ Itens = 0; Bytes = [long]0; Rodou = $false } }
    return $r
}

function New-Contexto($Fila, [bool]$Console, $Sinal) {
    $script:Ctx = @{ Fila = $Fila; Console = $Console; Escritor = $null; ArquivoLog = ''; PastaLogs = ''
                     Linhas = $null; Resumo = (New-Resumo); Sinal = $Sinal; Progresso = $null; FilaExterna = $null }
}
function Test-Cancelado { return [bool]($script:Ctx.Sinal -and $script:Ctx.Sinal.Cancelar) }

function Send-Interface($Mensagem) { if ($script:Ctx.Fila) { $script:Ctx.Fila.Enqueue($Mensagem) } }

function Get-TotalLimpo($R) { return [long]($R.BytesLiberados + $R.BytesLixeira + $R.BytesQuarentena) }

function Add-Limpo([string]$Tarefa, [int]$Itens, [long]$Bytes, [string]$Tipo) {
    # Soma o quanto foi limpo (total e por tarefa) e avisa a interface (contador ao vivo)
    $r = $script:Ctx.Resumo
    $r.Removidos += $Itens
    switch ($Tipo) {
        'liberado'   { $r.BytesLiberados += $Bytes }
        'lixeira'    { $r.BytesLixeira += $Bytes }
        'quarentena' { $r.BytesQuarentena += $Bytes }
    }
    $r.PorTarefa[$Tarefa].Itens += $Itens
    $r.PorTarefa[$Tarefa].Bytes += $Bytes
    Send-Interface @{ Tipo = 'contador'; Itens = $r.Removidos; Bytes = (Get-TotalLimpo $r) }
}

function Write-Registro([string]$Texto, [string]$Nivel = 'info') {
    $linha = '[{0:HH:mm:ss}] {1}' -f (Get-Date), $Texto
    if ($script:Ctx.Escritor) { try { $script:Ctx.Escritor.WriteLine($linha) } catch { } }
    if ($script:Ctx.Console) { Write-Host $linha }
    if ($null -ne $script:Ctx.Linhas -and $script:Ctx.Linhas.Count -lt 3000) { [void]$script:Ctx.Linhas.Add($Texto) }
    Send-Interface @{ Tipo = 'log'; Texto = $Texto; Nivel = $Nivel }
}
function Add-Aviso([string]$Texto) {
    [void]$script:Ctx.Resumo.Avisos.Add($Texto)
    Write-Registro "⚠ $Texto" 'aviso'
}
function Add-Erro([string]$Texto) {
    $script:Ctx.Resumo.Erros++
    Write-Registro "✖ $Texto" 'erro'
}

function Open-Log([string]$Cabecalho) {
    $nome = '{0}_{1}_{2:yyyy-MM-dd_HHmm}.log' -f $env:COMPUTERNAME, ($env:USERNAME -replace '[\\/:*?"<>|]', '-'), (Get-Date)
    # Se a pasta do programa for só leitura, usa o perfil do usuário
    foreach ($d in @((Join-Path $script:PastaScript 'logs'), (Join-Path $env:LOCALAPPDATA 'ArrumaPC\logs'))) {
        try {
            [void][IO.Directory]::CreateDirectory($d)
            $arq = Join-Path $d $nome
            $script:Ctx.Escritor = New-Object IO.StreamWriter($arq, $true, (New-Object Text.UTF8Encoding($true)))
            $script:Ctx.Escritor.AutoFlush = $true
            $script:Ctx.ArquivoLog = $arq
            $script:Ctx.PastaLogs = $d
            break
        } catch { $script:Ctx.Escritor = $null }
    }
    Write-Registro "===== ArrumaPC | $Cabecalho | PC: $env:COMPUTERNAME | Usuário: $env:USERNAME ====="
}
function Close-Log {
    if ($script:Ctx.Escritor) { try { $script:Ctx.Escritor.Dispose() } catch { }; $script:Ctx.Escritor = $null }
}
function Remove-LogsAntigos([string]$Pasta, [int]$Dias) {
    # Só arquivos com o formato de nome dos nossos logs, direto na pasta de logs
    if (-not $Pasta) { return }
    $limite = (Get-Date).AddDays(-$Dias)
    foreach ($f in [IO.Directory]::GetFiles($Pasta, '*.log')) {
        if ([IO.Path]::GetFileName($f) -match '_\d{4}-\d{2}-\d{2}_\d{4}\.log$' -and [IO.File]::GetLastWriteTime($f) -lt $limite) {
            try { [IO.File]::Delete($f) } catch { }
        }
    }
}

function Test-Admin {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# =====================================================================
#  PLANO (só leitura): o que seria feito
# =====================================================================
function New-ItemPlano([string]$Tarefa, [string]$Acao, [string]$Raiz, $Entrada, [long]$Bytes, [int]$Maior, [bool]$PorIdade, [string]$Motivo, [int]$Dias = 0) {
    return [pscustomobject]@{ Tarefa = $Tarefa; Acao = $Acao; Raiz = $Raiz; Caminho = $Entrada.Caminho; EhPasta = $Entrada.EhPasta
        Bytes = $Bytes; MaiorCaminho = $Maior; PorIdade = $PorIdade; Motivo = $Motivo; Dias = $Dias }
}
function Get-AcaoPadrao($Cfg) { if ($Cfg.UsarLixeira) { return 'lixeira' } else { return 'apagar' } }

function Get-PlanoArea([string]$Raiz, $Cfg, [string]$Tarefa, [string]$Acao, [bool]$ManterAtalhos) {
    # Serve para a área do usuário e para a pública
    $itens = New-Object Collections.ArrayList
    $nossos = @($Cfg.Atalhos | ForEach-Object { "$($_.nome).lnk" })
    foreach ($e in [ArrumaPC.Nativo]::Listar($Raiz)) {
        if (Test-Cancelado) { break }
        if (-not $e.EhPasta -and $e.Nome -ieq 'desktop.ini') { continue }      # arquivo do próprio Windows
        if ($ManterAtalhos -and -not $e.EhPasta -and ($nossos -icontains $e.Nome)) { continue }
        if ($e.EhLink) { Write-Registro "Mantido (link ou nuvem): $($e.Caminho)"; continue }
        if ($e.EhPasta -and (Test-ContemProtegida $e.Caminho)) { Write-Registro "Mantido (pasta protegida): $($e.Caminho)"; continue }
        if ((Test-Excluido $e $Cfg -Area) -or ($e.EhPasta -and (Test-ContemExclusao $e.Caminho $Cfg))) {
            Write-Registro "Mantido (exclusão do config): $($e.Caminho)"; continue
        }
        $estado = Get-EstadoProjeto $e $Cfg
        if ($estado -eq 'ativo') {
            Write-Registro "Mantido no canto da área de trabalho (projeto em uso): $($e.Caminho)"
            $script:Ctx.Resumo.Mantidos++
            continue
        }
        $b = $e.Tamanho; $maior = $e.Caminho.Length
        if ($e.EhPasta) {
            $m = [ArrumaPC.Nativo]::Medir($e.Caminho, [DateTime]::MaxValue, $false)
            $b = $m.Bytes; $maior = [math]::Max($maior, $m.MaiorCaminho)
        }
        $motivo = if ($estado -eq 'parado') { "projeto parado há mais de $($Cfg.DiasProjetos) dias" } else { 'área de trabalho' }
        [void]$itens.Add((New-ItemPlano $Tarefa $Acao $Raiz $e $b $maior ($estado -eq 'parado') $motivo $Cfg.DiasProjetos))
    }
    return , $itens
}

function Get-PlanoPasta([string]$Raiz, $Cfg) {
    # Downloads/Documentos: só ARQUIVOS soltos antigos. Projetos são ignorados aqui (tarefa própria).
    $itens = New-Object Collections.ArrayList
    $limite = [DateTime]::UtcNow.AddDays(-$Cfg.Dias)
    $acao = Get-AcaoPadrao $Cfg
    if (Test-RaizEhProjeto ([ArrumaPC.Nativo]::Listar($Raiz)) $Cfg) {
        Add-Aviso "'$Raiz' é ela mesma um projeto; não mexi em nada dentro."
        return , $itens
    }
    $pilha = New-Object Collections.Stack
    $pilha.Push($Raiz)
    while ($pilha.Count -gt 0 -and -not (Test-Cancelado)) {
        $dir = $pilha.Pop()
        try { $l = [ArrumaPC.Nativo]::Listar($dir) } catch { $script:Ctx.Resumo.Pulados++; Write-Registro "Pulado (sem acesso): $dir"; continue }
        if ($dir -ine $Raiz -and $null -ne [ArrumaPC.Nativo]::Detectar($l, $Cfg.Regras)) { continue }
        foreach ($e in $l) {
            if ($e.EhLink -or $e.EhSistema) { continue }                 # links, nuvem e arquivos do Windows
            if (Test-Excluido $e $Cfg) { continue }
            if ($e.EhPasta) {
                # Outra pasta conhecida aqui dentro (ex.: Documentos dentro de Downloads) é tratada à parte
                if ($script:Protegidas -icontains $e.Caminho) { continue }
                $pilha.Push($e.Caminho); continue
            }
            if ($null -ne [ArrumaPC.Nativo]::DetectarArquivo($e.Nome, $Cfg.Regras) -or [ArrumaPC.Nativo]::EhAcompanhante($e.Nome, $Cfg.Regras)) { continue }
            if ($e.UltimoUso -lt $limite) {
                $d = [int][math]::Floor(([DateTime]::UtcNow - $e.UltimoUso).TotalDays)
                [void]$itens.Add((New-ItemPlano 'downloadsEDocumentos' $acao $Raiz $e $e.Tamanho $e.Caminho.Length $true "sem uso há $d dias" $Cfg.Dias))
            }
        }
    }
    return , $itens
}
function Invoke-LimpezaPasta([string]$Tarefa, [string]$Raiz, [DateTime]$Corte, [string]$SoPadrao, [bool]$Simular) {
    # Apaga de vez o CONTEÚDO de uma pasta temporária (a pasta em si fica)
    $rx = if ($SoPadrao) { [ArrumaPC.Nativo]::Padrao($SoPadrao) } else { $null }
    $tot = New-Object ArrumaPC.Limpeza
    foreach ($e in [ArrumaPC.Nativo]::Listar($Raiz)) {
        if (Test-Cancelado) { break }
        if ($rx -and ($e.EhPasta -or -not $rx.IsMatch($e.Nome))) { continue }
        if ($e.EhPasta -and (Test-ContemProtegida $e.Caminho)) { continue }
        $r = New-Object ArrumaPC.Limpeza
        [void][ArrumaPC.Nativo]::Apagar($e, $Raiz, $Corte, $r, $Simular)
        $tot.Removidos += $r.Removidos; $tot.Bytes += $r.Bytes; $tot.Pulados += $r.Pulados; $tot.Recentes += $r.Recentes
        if ($r.Removidos -gt 0) {
            $verbo = if ($Simular) { 'Apagaria' } else { 'Apagado' }
            Write-Registro "$verbo (temporário): $($e.Caminho)  [$($r.Removidos) arq., $(Format-Tamanho $r.Bytes)]"
            if (-not $Simular) { Add-Limpo $Tarefa $r.Removidos $r.Bytes 'liberado' }
        }
    }
    if ($tot.Pulados) { Write-Registro "Em uso ou sem acesso em ${Raiz}: $($tot.Pulados) pulados" }
    if ($tot.Recentes) { Write-Registro "Recentes demais em ${Raiz}: $($tot.Recentes) mantidos" }
    return $tot
}

function Get-Lixeira([int]$Dias) {
    # Itens da Lixeira DESTE usuário apagados há mais de N dias. Lê os arquivos $I (metadados).
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $limite = [DateTime]::UtcNow.AddDays(-$Dias)
    $achados = New-Object Collections.ArrayList
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
        if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
        $base = "$($d.Name)`$Recycle.Bin\$sid"
        $v = [ArrumaPC.Nativo]::Ver($base)
        if ($null -eq $v -or -not $v.EhPasta -or $v.EhLink) { continue }
        $base = [ArrumaPC.Nativo]::CaminhoReal($base)      # ex.: "$RECYCLE.BIN" em maiúsculas
        if (-not $base) { continue }
        try { $l = [ArrumaPC.Nativo]::Listar($base) } catch { continue }
        $porNome = @{}
        foreach ($e in $l) { $porNome[$e.Nome] = $e }
        foreach ($e in $l) {
            if ($e.EhPasta -or $e.EhLink -or $e.Nome -notmatch '^\$I[A-Z0-9]{6}') { continue }
            try { $by = [IO.File]::ReadAllBytes($e.Caminho) } catch { continue }
            if ($by.Length -lt 24) { continue }
            try { $quando = [DateTime]::FromFileTimeUtc([BitConverter]::ToInt64($by, 16)) } catch { continue }
            if ($Dias -gt 0 -and $quando -ge $limite) { continue }
            $bytes = [BitConverter]::ToInt64($by, 8)
            [void]$achados.Add(@{ Base = $base; I = $e; R = $porNome['$R' + $e.Nome.Substring(2)]; Bytes = [math]::Max([long]0, $bytes) })
        }
    }
    return , $achados
}

function Get-PlanoAtalhos($Cfg) {
    $l = New-Object Collections.ArrayList
    foreach ($a in $Cfg.Atalhos) {
        $alvo = $null
        foreach ($c in @($a.caminhos)) {
            $x = [Environment]::ExpandEnvironmentVariables([string]$c)
            if ($x -notmatch '%' -and [IO.File]::Exists($x)) { $alvo = $x; break }
        }
        # App da Loja: abre pelo Explorer com o identificador do app
        $id = [string](Get-Valor $a 'appId' ''); $arg = ''
        if ($id -match $script:RxAppId) { $alvo = Join-Path $script:Pastas.Windows 'explorer.exe'; $arg = "shell:AppsFolder\$id" }
        [void]$l.Add(@{ Nome = [string]$a.nome; Alvo = $alvo; Args = $arg })
    }
    return , $l
}

# Tarefas novas da 1.2 (Blender e Unreal): todas "limpam o conteúdo de pastas de cache", apagando de vez
$script:TarefasExtras = @('cachesBlender', 'lixoUnreal', 'cacheUnreal')
function Invoke-TarefaExtra([string]$Tarefa, $Cfg, [bool]$Simular) {
    # Devolve um resultado (ArrumaPC.Limpeza) por pasta limpa
    $r = New-Object Collections.ArrayList
    switch ($Tarefa) {
        'cachesBlender' {
            foreach ($c in (Get-CachesSeguros $Cfg $Cfg.CachesBlender)) { [void]$r.Add((Invoke-LimpezaPasta $Tarefa $c ([DateTime]::MaxValue) '' $Simular)) }
        }
        'lixoUnreal' {
            # Com a Unreal aberta não dá para saber qual projeto está em uso: não mexe em nenhum
            if (Test-UnrealAberta) { Add-Aviso 'A Unreal está aberta: o lixo dos projetos Unreal não foi limpo. Feche a Unreal e tente de novo.'; break }
            foreach ($a in (Get-AlvosUnreal $Cfg)) {
                if (Test-Cancelado) { break }
                [void]$r.Add((Invoke-LimpezaPasta $Tarefa $a.Pasta ([DateTime]::MaxValue) '' $Simular))
            }
        }
        'cacheUnreal' {
            $caches = Get-CachesShaderUnreal
            if (-not $caches.Count) { break }
            if ($Simular) {
                if (Test-UnrealAberta) { Add-Aviso 'A Unreal está aberta: na hora de arrumar, o cache de shaders será pulado.' }
            } elseif (-not (Stop-ZenServer)) { break }
            Add-Aviso 'Cache de shaders da Unreal: a próxima vez que abrir cada projeto, a Unreal vai recompilar os shaders (pode demorar bastante).'
            foreach ($c in $caches) { [void]$r.Add((Invoke-LimpezaPasta $Tarefa $c ([DateTime]::MaxValue) '' $Simular)) }
        }
    }
    return , $r
}
function Add-ExtraPlano($Plano, [string]$Tarefa, $X) {
    if (-not $Plano.Extras.Contains($Tarefa)) { $Plano.Extras[$Tarefa] = @{ Arquivos = 0; Bytes = [long]0 } }
    $Plano.Extras[$Tarefa].Arquivos += $X.Removidos
    $Plano.Extras[$Tarefa].Bytes += $X.Bytes
}

function New-Plano($Cfg, $Tarefas) {
    Write-Registro 'Verificando o que precisa ser arrumado…'
    $plano = @{ Itens = (New-Object Collections.ArrayList); Atalhos = @(); TempArquivos = 0; TempBytes = [long]0; CacheArquivos = 0; CacheBytes = [long]0
                SisItens = 0; SisBytes = [long]0; LixeiraItens = 0; LixeiraBytes = [long]0; Extras = [ordered]@{} }
    foreach ($t in $script:NomesTarefas.Keys) {
        if (-not $Tarefas[$t] -or (Test-Cancelado)) { continue }
        Send-Interface @{ Tipo = 'etapa'; Texto = "Verificando: $($script:NomesTarefas[$t])…" }
        try {
            switch ($t) {
                'areaDeTrabalho' {
                    $r = Get-RaizSegura $script:Pastas.AreaDeTrabalho
                    foreach ($i in (Get-PlanoArea $r $Cfg $t (Get-AcaoPadrao $Cfg) $true)) { [void]$plano.Itens.Add($i) }
                    $plano.Atalhos = Get-PlanoAtalhos $Cfg
                }
                'downloadsEDocumentos' {
                    foreach ($r in (Resolve-Raizes $Cfg.PastasLimpar $true)) { foreach ($i in (Get-PlanoPasta $r $Cfg)) { [void]$plano.Itens.Add($i) } }
                }
                'projetosAntigos' {
                    $raizes = Resolve-Raizes $Cfg.PastasProjetos $false
                    # A Área de Trabalho já decidiu sobre os projetos dela
                    if ($Tarefas.areaDeTrabalho) { $ar = Get-RaizSegura $script:Pastas.AreaDeTrabalho; $raizes = [string[]]@($raizes | Where-Object { $_ -ine $ar }) }
                    foreach ($i in (Get-PlanoProjetos $raizes $Cfg $plano.Itens)) { [void]$plano.Itens.Add($i) }
                }
                'cachesFerramentas' {
                    foreach ($c in (Get-CachesSeguros $Cfg)) {
                        $x = Invoke-LimpezaPasta $t $c ([DateTime]::MaxValue) '' $true
                        $plano.CacheArquivos += $x.Removidos; $plano.CacheBytes += $x.Bytes
                    }
                }
                { $_ -in $script:TarefasExtras } {
                    foreach ($x in (Invoke-TarefaExtra $t $Cfg $true)) { Add-ExtraPlano $plano $t $x }
                }
                'temporarios' {
                    $x = Invoke-LimpezaPasta $t (Get-TempSegura) ([DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras)) '' $true
                    $plano.TempArquivos = $x.Removidos; $plano.TempBytes = $x.Bytes
                }
                'esvaziarLixeira' {
                    foreach ($x in (Get-Lixeira $Cfg.DiasLixeira)) { $plano.LixeiraItens++; $plano.LixeiraBytes += $x.Bytes }
                }
            }
        } catch { Add-Erro "$($script:NomesTarefas[$t]): $($_.Exception.Message)" }
    }
    if (-not (Test-Cancelado)) {
        $acoes = Get-AcoesDasTarefas $Cfg $Tarefas
        if ($acoes.Count) {
            Send-Interface @{ Tipo = 'etapa'; Texto = 'Verificando a parte do sistema…' }
            $s = Invoke-ParteSistema $Cfg $acoes $true
            if ($s) { foreach ($a in $s.PSObject.Properties) { $plano.SisItens += [int]$a.Value.itens; $plano.SisBytes += [long]$a.Value.liberados + [long]$a.Value.quarentena } }
        }
    }
    $by = [long]0; foreach ($i in $plano.Itens) { $by += $i.Bytes }
    $ex = [long]0; foreach ($v in $plano.Extras.Values) { $ex += $v.Bytes }
    $plano.BytesItens = $by
    $plano.BytesTotal = [long]($by + $plano.TempBytes + $plano.CacheBytes + $plano.SisBytes + $plano.LixeiraBytes + $ex)
    $plano.Mantidos = $script:Ctx.Resumo.Mantidos
    $plano.Pulados = $script:Ctx.Resumo.Pulados
    return $plano
}
function Show-Plano($Plano, $Cfg) {
    # Escreve o plano no log (simulação)
    foreach ($i in $Plano.Itens) {
        $v = if ($i.Acao -eq 'lixeira') { 'Iria para a Lixeira' } else { 'Seria apagado de vez' }
        Write-Registro "${v}: $($i.Caminho)  [$($i.Motivo), $(Format-Tamanho $i.Bytes)]"
        $c = Get-MotivoNaoCabe $i
        if ($c) { Write-Registro "   ↳ mas seria PULADO: $c" 'aviso' }
    }
    foreach ($a in $Plano.Atalhos) {
        if ($a.Alvo) { Write-Registro "Atalho: $($a.Nome) → $($a.Alvo)" } else { Write-Registro "Atalho pulado (programa não encontrado): $($a.Nome)" 'aviso' }
    }
    Write-Registro 'RESUMO DA SIMULAÇÃO (nada foi alterado):'
    Write-Registro "  Limparia ao todo: $(Format-Tamanho $Plano.BytesTotal)"
    Write-Registro "  Área de trabalho, Downloads, Documentos e projetos: $($Plano.Itens.Count) itens ($(Format-Tamanho $Plano.BytesItens))"
    Write-Registro "  Caches de ferramentas: $($Plano.CacheArquivos) arquivos ($(Format-Tamanho $Plano.CacheBytes))"
    foreach ($k in $Plano.Extras.Keys) { Write-Registro "  $($script:NomesTarefas[$k]): $($Plano.Extras[$k].Arquivos) arquivos ($(Format-Tamanho $Plano.Extras[$k].Bytes))" }
    Write-Registro "  Temporários: $($Plano.TempArquivos) arquivos ($(Format-Tamanho $Plano.TempBytes))"
    Write-Registro "  Sistema: $($Plano.SisItens) itens ($(Format-Tamanho $Plano.SisBytes))"
    Write-Registro "  Lixeira com mais de $($Cfg.DiasLixeira) dias: $($Plano.LixeiraItens) itens ($(Format-Tamanho $Plano.LixeiraBytes))"
    Write-Registro "  Projetos em uso mantidos: $($Plano.Mantidos)"
}

# =====================================================================
#  EXECUÇÃO
# =====================================================================
function Get-MotivoNaoCabe($Item) {
    # Devolve o motivo se o Windows fosse APAGAR DE VEZ em vez de reciclar; '' se cabe na Lixeira.
    if ($Item.Acao -ne 'lixeira') { return '' }
    if ($Item.MaiorCaminho -gt 258) { return 'nome de arquivo longo demais para a Lixeira' }
    $raiz = [IO.Path]::GetPathRoot($Item.Caminho)
    $d = New-Object IO.DriveInfo($raiz)
    if ($d.DriveType -ne 'Fixed') { return 'este disco não tem Lixeira' }
    foreach ($h in 'HKCU:', 'HKLM:') {
        $p = Get-ItemProperty -LiteralPath "$h\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" -ErrorAction SilentlyContinue
        if ((Get-Valor $p 'NoRecycleFiles' 0) -eq 1) { return 'a Lixeira está desligada por política' }
    }
    $cap = [long]0
    if ([ArrumaPC.Nativo]::GuidDoVolume($raiz) -match '(\{[0-9a-fA-F-]+\})') {
        $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\BitBucket\Volume\$($Matches[1])"
        $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if ((Get-Valor $p 'NukeOnDelete' 0) -eq 1) { return 'a Lixeira está desligada neste disco' }
        $cap = [long](Get-Valor $p 'MaxCapacity' 0) * 1MB
    }
    # Sem registro ainda: usa uma estimativa conservadora (3% do disco)
    if ($cap -le 0) { $cap = [long]($d.TotalSize * 0.03) }
    if ($Item.Bytes -gt $cap) { return "não cabe na Lixeira: $(Format-Tamanho $Item.Bytes)" }
    return ''
}

function Invoke-Remocao($Item, $Cfg) {
    # Última conferência antes de mexer: raiz ainda válida, sem links no caminho, ainda antigo
    if ((Get-RaizSegura $Item.Raiz) -ine $Item.Raiz) { throw 'a pasta mudou de lugar' }
    if (-not [ArrumaPC.Nativo]::Confere($Item.Caminho, $Item.Raiz)) { throw 'sumiu ou não passou na conferência de segurança' }
    if ($Item.EhPasta -and (Test-ContemProtegida $Item.Caminho)) { throw 'pasta protegida' }
    if ($Item.PorIdade) {
        $lim = [DateTime]::UtcNow.AddDays(-$(if ($Item.Dias) { $Item.Dias } else { $Cfg.Dias }))
        if ($Item.EhPasta) {
            $m = [ArrumaPC.Nativo]::Medir($Item.Caminho, $lim, $true)
            if ($m.Incompleto -or $m.UltimoUso -ge $lim) { throw 'foi usado agora há pouco' }
        } elseif ([ArrumaPC.Nativo]::Ver($Item.Caminho).UltimoUso -ge $lim) { throw 'foi usado agora há pouco' }
    }
    if ($Item.Acao -eq 'lixeira') {
        $nc = Get-MotivoNaoCabe $Item
        if ($nc) { $script:Ctx.Resumo.Pulados++; Write-Registro "Pulado ($nc): $($Item.Caminho)" 'aviso'; return $false }
        if ([ArrumaPC.Nativo]::Reciclar($Item.Caminho)) {
            Write-Registro "Lixeira: $($Item.Caminho)  [$($Item.Motivo), $(Format-Tamanho $Item.Bytes)]"
            Add-Limpo $Item.Tarefa 1 $Item.Bytes 'lixeira'
            return $true
        }
    } else {
        $r = New-Object ArrumaPC.Limpeza
        $ok = [ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($Item.Caminho), $Item.Raiz, [DateTime]::MaxValue, $r, $false)
        if ($r.Removidos -gt 0 -or $ok) {
            Write-Registro "Apagado de vez: $($Item.Caminho)  [$(Format-Tamanho $r.Bytes)]"
            Add-Limpo $Item.Tarefa 1 $r.Bytes 'liberado'
        }
        if ($ok) { return $true }
    }
    $script:Ctx.Resumo.Pulados++
    Write-Registro "Pulado (em uso ou sem permissão): $($Item.Caminho)"
    return $false
}

function Remove-PastasVazias($Pais, $Cfg) {
    # Só pastas que ESTA execução esvaziou; sobe até a raiz (que nunca é removida)
    foreach ($p in $Pais.GetEnumerator()) {
        $dir = $p.Key; $raiz = $p.Value
        while ([ArrumaPC.Nativo]::Dentro($dir, $raiz) -and -not (Test-ContemProtegida $dir)) {
            $e = [ArrumaPC.Nativo]::Ver($dir)
            if ($null -ne $e) {
                if ($e.EhLink -or (Test-Excluido $e $Cfg)) { break }
                if (-not [ArrumaPC.Nativo]::ApagarPastaVazia($dir, $raiz)) { break }
                $script:Ctx.Resumo.PastasVazias++
                Write-Registro "Pasta vazia removida: $dir"
            }
            $dir = [IO.Path]::GetDirectoryName($dir)
        }
    }
}

function Clear-LixeiraAntiga($Cfg) {
    $n = 0
    foreach ($x in (Get-Lixeira $Cfg.DiasLixeira)) {
        if (Test-Cancelado) { break }
        $r = New-Object ArrumaPC.Limpeza
        $ok = $true
        if ($x.R) { $ok = [ArrumaPC.Nativo]::Apagar($x.R, $x.Base, [DateTime]::MaxValue, $r, $false) }
        if ($ok) {
            [void][ArrumaPC.Nativo]::Apagar($x.I, $x.Base, [DateTime]::MaxValue, (New-Object ArrumaPC.Limpeza), $false)
            $n++
            Add-Limpo 'esvaziarLixeira' 1 $r.Bytes 'liberado'
        } else {
            $script:Ctx.Resumo.Pulados++
            if ($r.Bytes) { Add-Limpo 'esvaziarLixeira' 0 $r.Bytes 'liberado' }
        }
    }
    Write-Registro "Lixeira: $n itens com mais de $($Cfg.DiasLixeira) dias apagados de vez"
    if ($n) { [ArrumaPC.Nativo]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero) }
}

function Set-Atalhos($Plano) {
    $area = Get-RaizSegura $script:Pastas.AreaDeTrabalho
    $ws = New-Object -ComObject WScript.Shell
    foreach ($a in $Plano.Atalhos) {
        if (-not $a.Alvo) { Write-Registro "Atalho pulado (programa não encontrado): $($a.Nome)" 'aviso'; continue }
        try {
            $arq = Join-Path $area "$($a.Nome).lnk"
            $s = $ws.CreateShortcut($arq)
            if ($s.TargetPath -ine $a.Alvo -or [string]$s.Arguments -cne [string]$a.Args -or -not [IO.File]::Exists($arq)) {
                $s.TargetPath = $a.Alvo
                $s.WorkingDirectory = [IO.Path]::GetDirectoryName($a.Alvo)
                $s.IconLocation = "$($a.Alvo),0"
                $s.Arguments = [string]$a.Args
                $s.Save()
                [void]$script:Ctx.Resumo.Atalhos.Add($a.Nome)
                Write-Registro "Atalho criado: $($a.Nome) → $($a.Alvo)"
            } else {
                [void]$script:Ctx.Resumo.Atalhos.Add("$($a.Nome) (já existia)")
                Write-Registro "Atalho já estava certo: $($a.Nome)"
            }
        } catch { Add-Erro "Atalho $($a.Nome): $($_.Exception.Message)" }
    }
}

function Set-IconesArea($Plano, $Cfg) {
    $lix = '{645FF040-5081-101B-9F08-00AA002F954E}'
    if ($Cfg.MostrarLixeira) {
        try {
            $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'
            if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k -Force) }
            [void](New-ItemProperty -LiteralPath $k -Name $lix -Value 0 -PropertyType DWord -Force)
            Write-Registro 'Ícone da Lixeira: visível'
        } catch { Add-Erro "Ícone da Lixeira: $($_.Exception.Message)" }
    }
    # Avisa o Explorer que a área mudou (sem reiniciar nada)
    [ArrumaPC.Nativo]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    if (-not $Cfg.OrganizarIcones) { return }
    $topo = @("::$lix") + @($Plano.Atalhos | Where-Object { $_.Alvo } | ForEach-Object { Join-Path $script:Pastas.AreaDeTrabalho "$($_.Nome).lnk" })
    for ($t = 1; $t -le 4; $t++) {
        try {
            if ($t -eq 1) { [ArrumaPC.AreaTrabalho]::Atualizar() }
            Start-Sleep -Milliseconds 900      # tempo para o Explorer mostrar os ícones novos
            $nomes = @([ArrumaPC.AreaTrabalho]::Listar() | ForEach-Object { $_.Nome })
            $faltam = @($topo | Where-Object { $nomes -inotcontains $_ })
            if ($faltam.Count -eq 0 -or $t -eq 4) {
                if ($Cfg.Modo -eq 'padrao') { $n = [ArrumaPC.AreaTrabalho]::Organizar([string[]]$topo, $Cfg.CantoInferior, $false).Count }
                else {
                    $pc = @(); $pl = @()
                    foreach ($x in $topo) {
                        $nm = $(if ($x -eq "::$lix") { 'Lixeira' } else { [IO.Path]::GetFileNameWithoutExtension($x) })
                        $p = @($Cfg.Posicoes | Where-Object { $_.nome -ieq $nm })
                        if ($p.Count) { $pc += [int]$p[0].col; $pl += [int]$p[0].lin } else { $pc += -1; $pl += -1 }
                    }
                    $n = [ArrumaPC.AreaTrabalho]::Posicionar([string[]]$topo, [int[]]$pc, [int[]]$pl, ($Cfg.Modo -eq 'simples'), $false).Count
                }
                Write-Registro "Ícones organizados: $n (modo $($Cfg.Modo))"
                return
            }
        } catch {
            if ($t -lt 4) { continue }
            # Reserva: sem Explorer respondendo, deixa no registro para o próximo logon
            try {
                $k = 'HKCU:\Software\Microsoft\Windows\Shell\Bags\1\Desktop'
                if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k -Force) }
                $f = [int](Get-Valor (Get-ItemProperty -LiteralPath $k) 'FFlags' 0x40200224)
                [void](New-ItemProperty -LiteralPath $k -Name FFlags -Value (($f -band (-bnot 1)) -bor 4) -PropertyType DWord -Force)
            } catch { }
            Add-Aviso "Não consegui organizar os ícones agora: $($_.Exception.Message)"
        }
    }
}

function Invoke-Plano($Plano, $Cfg, $Tarefas) {
    $total = $Plano.Itens.Count + 4
    $feito = 0
    $res = $script:Ctx.Resumo
    $res.Mantidos = $Plano.Mantidos
    $res.Pulados = $Plano.Pulados
    foreach ($t in $script:NomesTarefas.Keys) { $res.PorTarefa[$t].Rodou = [bool]$Tarefas[$t] }

    # A Lixeira antiga primeiro: assim o que for para a Lixeira AGORA continua recuperável
    if ($Tarefas.esvaziarLixeira -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Esvaziando a Lixeira antiga…' }
        try { Clear-LixeiraAntiga $Cfg } catch { Add-Erro "Lixeira: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    $acoes = Get-AcoesDasTarefas $Cfg $Tarefas
    if ($acoes.Count -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Limpando a parte do sistema…' }
        try { [void](Invoke-ParteSistema $Cfg $acoes $false) } catch { Add-Erro "Sistema: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    $pais = @{}
    foreach ($i in $Plano.Itens) {
        if (Test-Cancelado) { Add-Aviso 'Cancelado antes de terminar.'; break }
        Send-Interface @{ Tipo = 'etapa'; Texto = [IO.Path]::GetFileName($i.Caminho) }
        try {
            if ((Invoke-Remocao $i $Cfg) -and $i.Tarefa -in 'downloadsEDocumentos', 'projetosAntigos') { $pais[[IO.Path]::GetDirectoryName($i.Caminho)] = $i.Raiz }
        } catch { $res.Pulados++; Write-Registro "Pulado ($($_.Exception.Message)): $($i.Caminho)" }
        $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }
    }
    try { Remove-PastasVazias $pais $Cfg } catch { Add-Erro "Pastas vazias: $($_.Exception.Message)" }

    if ($Tarefas.cachesFerramentas -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Limpando caches de ferramentas…' }
        try {
            foreach ($c in (Get-CachesSeguros $Cfg)) {
                $x = Invoke-LimpezaPasta 'cachesFerramentas' $c ([DateTime]::MaxValue) '' $false
                $res.Pulados += $x.Pulados
            }
        } catch { Add-Erro "Caches: $($_.Exception.Message)" }
    }
    foreach ($t in $script:TarefasExtras) {
        if (-not $Tarefas[$t] -or (Test-Cancelado)) { continue }
        Send-Interface @{ Tipo = 'etapa'; Texto = "Limpando: $($script:NomesTarefas[$t])…" }
        try { foreach ($x in (Invoke-TarefaExtra $t $Cfg $false)) { $res.Pulados += $x.Pulados } }
        catch { Add-Erro "$($script:NomesTarefas[$t]): $($_.Exception.Message)" }
    }
    if ($Tarefas.temporarios -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Limpando arquivos temporários…' }
        try {
            $x = Invoke-LimpezaPasta 'temporarios' (Get-TempSegura) ([DateTime]::UtcNow.AddHours(-$Cfg.IdadeTempHoras)) '' $false
            $res.Pulados += $x.Pulados
        } catch { Add-Erro "Temporários: $($_.Exception.Message)" }
    }
    $feito++; Send-Interface @{ Tipo = 'progresso'; Valor = $feito; Maximo = $total }

    if ($Tarefas.areaDeTrabalho -and -not (Test-Cancelado)) {
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Atalhos e ícones…' }
        try { Set-Atalhos $Plano; Set-IconesArea $Plano $Cfg } catch { Add-Erro "Área de trabalho: $($_.Exception.Message)" }
    }
    Send-Interface @{ Tipo = 'progresso'; Valor = $total; Maximo = $total }
    try { Remove-LogsAntigos $script:Ctx.PastaLogs $Cfg.DiasLogs } catch { }
    foreach ($l in (Get-TextoResumo $res)) { Write-Registro $l }
}

function Get-TextoResumo($R) {
    $l = New-Object Collections.ArrayList
    [void]$l.Add("RESUMO: $(Format-Tamanho (Get-TotalLimpo $R)) limpos (itens: $($R.Removidos))")
    [void]$l.Add("  Liberado no disco agora: $(Format-Tamanho $R.BytesLiberados)")
    [void]$l.Add("  Foi para a Lixeira (libera quando ela for esvaziada): $(Format-Tamanho $R.BytesLixeira)")
    if ($R.BytesQuarentena) { [void]$l.Add("  Foi para a quarentena: $(Format-Tamanho $R.BytesQuarentena)") }
    foreach ($t in $script:NomesTarefas.Keys) {
        $p = $R.PorTarefa[$t]
        if ($p.Rodou) { [void]$l.Add("  • $($script:NomesTarefas[$t]): $(Format-Tamanho $p.Bytes) ($($p.Itens) itens)") }
    }
    [void]$l.Add("  Pulados: $($R.Pulados) | Projetos mantidos: $($R.Mantidos) | Pastas vazias: $($R.PastasVazias) | Erros: $($R.Erros)")
    [void]$l.Add('  Atalhos: ' + $(if ($R.Atalhos.Count) { $R.Atalhos -join ', ' } else { 'nenhum' }))
    return , $l
}

