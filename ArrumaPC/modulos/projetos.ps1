# =====================================================================
#  PROJETOS E CACHES DE FERRAMENTAS
# =====================================================================
function Get-EstadoProjeto($Entrada, $Cfg) {
    # 'nao' = não é projeto; 'ativo' = usado há pouco (ou não deu para conferir); 'parado' = pode ir embora
    $limite = [DateTime]::UtcNow.AddDays(-$Cfg.DiasProjetos)
    if ($Entrada.EhPasta) {
        if (-not [ArrumaPC.Nativo]::ContemProjeto($Entrada.Caminho, $Cfg.Regras, 5)) { return 'nao' }
        $m = [ArrumaPC.Nativo]::Medir($Entrada.Caminho, $limite, $true)
        if ($m.Incompleto -or $m.Arquivos -eq 0 -or $m.UltimoUso -ge $limite) { return 'ativo' }
        return 'parado'
    }
    if ($null -ne [ArrumaPC.Nativo]::DetectarArquivo($Entrada.Nome, $Cfg.Regras) -or [ArrumaPC.Nativo]::EhAcompanhante($Entrada.Nome, $Cfg.Regras)) {
        if ($Entrada.UltimoUso -ge $limite) { return 'ativo' } else { return 'parado' }
    }
    return 'nao'
}

function Test-RaizEhProjeto($Lista, $Cfg) {
    # A própria pasta varrida é um projeto? (ex.: alguém abriu o Unity direto em Documentos).
    # Só as regras fortes (pastas obrigatórias) contam: um package.json solto em Downloads não trava tudo.
    $fortes = [ArrumaPC.RegraTipo[]]@($Cfg.Regras | Where-Object { $_.EhPasta -and $_.Pastas.Length -gt 0 })
    return ($fortes.Count -gt 0 -and $null -ne [ArrumaPC.Nativo]::Detectar($Lista, $fortes))
}

function Get-PlanoProjetos([string[]]$Raizes, $Cfg, $JaNoPlano) {
    # Projetos inteiros sem uso há mais de DiasProjetos. Nunca arquivo solto de dentro de um projeto.
    $itens = New-Object Collections.ArrayList
    $limite = [DateTime]::UtcNow.AddDays(-$Cfg.DiasProjetos)
    $acao = Get-AcaoPadrao $Cfg
    $vistos = @{}
    foreach ($p in $JaNoPlano) { $vistos[$p.Caminho.ToLowerInvariant()] = 1 }
    foreach ($raiz in $Raizes) {
        if (Test-Cancelado) { break }
        if (Test-RaizEhProjeto ([ArrumaPC.Nativo]::Listar($raiz)) $Cfg) { Add-Aviso "'$raiz' é ela mesma um projeto; não mexi em nada dentro."; continue }
        [ArrumaPC.Buscador]::Cancelar = $false
        foreach ($p in [ArrumaPC.Buscador]::Procurar($raiz, $Cfg.Regras, $Cfg.RxNomes, $Cfg.RxCaminhosExcluidos, $script:Protegidas.ToArray(), $limite, $true)) {
            # Pastas conhecidas dentro de outras (Documentos dentro de Downloads) são achadas uma vez só
            if ($vistos.ContainsKey($p.Caminho.ToLowerInvariant())) { continue }
            $vistos[$p.Caminho.ToLowerInvariant()] = 1
            if ($p.Incompleto -or $p.Arquivos -eq 0 -or $p.UltimoUso -ge $limite -or
                ($p.EhPasta -and ((Test-ContemProtegida $p.Caminho) -or (Test-ContemExclusao $p.Caminho $Cfg)))) {
                $script:Ctx.Resumo.Mantidos++
                Write-Registro "Mantido (projeto $($p.Tipo) em uso): $($p.Caminho)"
                continue
            }
            $motivo = "projeto $($p.Tipo) parado há mais de $($Cfg.DiasProjetos) dias"
            foreach ($c in @($p.Caminho) + @($p.Extras)) {
                $e = [ArrumaPC.Nativo]::Ver($c)
                if ($null -eq $e) { continue }
                $b = if ($p.EhPasta) { $p.Bytes } else { $e.Tamanho }
                [void]$itens.Add((New-ItemPlano 'projetosAntigos' $acao $raiz $e $b $p.MaiorCaminho $true $motivo $Cfg.DiasProjetos))
            }
        }
    }
    return , $itens
}

function Resolve-Raizes([string[]]$Lista, [bool]$AvisarFaltando) {
    # Textos do config -> pastas reais e seguras, sem repetir
    $r = New-Object Collections.ArrayList
    foreach ($p in $Lista) {
        $x = Resolve-Pasta $p
        if (-not $x) { Add-Aviso "Pasta ignorada no config: '$p'"; continue }
        if (-not $AvisarFaltando -and -not [IO.Directory]::Exists($x)) { continue }
        try { $s = Get-RaizSegura $x } catch { Add-Aviso "Pasta '$p' não será limpa: $($_.Exception.Message)"; continue }
        if (@($r | Where-Object { $_ -ieq $s }).Count -eq 0) { [void]$r.Add($s) }
    }
    return , ([string[]]$r)
}

function Get-CachesSeguros($Cfg) {
    # Só aceita pasta de cache dentro do perfil do usuário, com "cache" no nome da última pasta,
    # e nunca SDK nem emulador do Android (usados em aula).
    $r = New-Object Collections.ArrayList
    $perfil = [ArrumaPC.Nativo]::CaminhoReal($env:USERPROFILE)
    foreach ($t in $Cfg.Caches) {
        $x = [Environment]::ExpandEnvironmentVariables($t).TrimEnd('\')
        if ($x -match '%' -or $x -notmatch '^[A-Za-z]:\\' -or (Split-Path $x) -match '[*?]') { Add-Aviso "Cache ignorado no config: '$t'"; continue }
        $pai = Split-Path $x; $nome = Split-Path $x -Leaf
        try { $l = [ArrumaPC.Nativo]::Listar($pai) } catch { continue }
        $rx = [ArrumaPC.Nativo]::Padrao($nome)
        foreach ($e in $l) {
            if (-not $e.EhPasta -or $e.EhLink -or -not $rx.IsMatch($e.Nome)) { continue }
            $real = [ArrumaPC.Nativo]::CaminhoReal($e.Caminho)
            $dentro = $false
            foreach ($b in @($perfil, [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Local), [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Roaming))) { if ($real -and [ArrumaPC.Nativo]::Dentro($real, $b)) { $dentro = $true } }
            if (-not $dentro -or (Split-Path $real -Leaf) -notmatch '(?i)cache' -or $real -match '(?i)\\(\.android|avd|sdk|android sdk)(\\|$)' -or (Test-ContemProtegida $real)) {
                Add-Aviso "Cache recusado por segurança: '$($e.Caminho)'"; continue
            }
            [void]$r.Add($real)
        }
    }
    return , $r
}
