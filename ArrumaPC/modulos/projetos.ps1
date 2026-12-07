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

function Expand-CaminhoCuringa([string]$Caminho) {
    # Expande * e ? em QUALQUER parte do caminho (ex.: Blender\*\scripts), pasta por pasta.
    # Pastas achadas pelo curinga nunca são atalhos de pasta (junction/link): não seguimos.
    $partes = $Caminho.Split('\')
    $atuais = New-Object Collections.Generic.List[string]
    $atuais.Add($partes[0] + '\')
    for ($i = 1; $i -lt $partes.Length; $i++) {
        $seg = $partes[$i]
        if (-not $seg) { continue }
        $prox = New-Object Collections.Generic.List[string]
        foreach ($base in $atuais) {
            if ($seg -match '[*?]') {
                try { $l = [ArrumaPC.Nativo]::Listar($base) } catch { continue }
                $rx = [ArrumaPC.Nativo]::Padrao($seg)
                foreach ($e in $l) { if ($e.EhPasta -and -not $e.EhLink -and $rx.IsMatch($e.Nome)) { $prox.Add($e.Caminho) } }
            } else {
                $c = $base.TrimEnd('\') + '\' + $seg
                $v = [ArrumaPC.Nativo]::Ver($c)
                if ($null -ne $v -and $v.EhPasta) { $prox.Add($c) }
            }
            if ($prox.Count -gt 500) { break }          # trava contra curinga largo demais
        }
        $atuais = $prox
        if ($atuais.Count -eq 0) { break }
    }
    return , $atuais.ToArray()
}

function Get-CachesSeguros($Cfg, $Lista = $null) {
    # Só aceita pasta de cache dentro do perfil do usuário, com "cache" no nome da última pasta,
    # e nunca SDK nem emulador do Android (usados em aula). Curinga pode ficar em qualquer parte do caminho.
    $r = New-Object Collections.ArrayList
    $perfil = [ArrumaPC.Nativo]::CaminhoReal($env:USERPROFILE)
    $bases = @($perfil, [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Local), [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Roaming))
    $fontes = if ($null -ne $Lista) { @($Lista) } else { @($Cfg.Caches) }
    foreach ($t in $fontes) {
        $x = [Environment]::ExpandEnvironmentVariables([string]$t).TrimEnd('\')
        if ($x -match '%' -or $x -notmatch '^[A-Za-z]:\\[^*?]') { Add-Aviso "Cache ignorado no config: '$t'"; continue }
        # A parte fixa (antes do primeiro curinga) tem que estar dentro do perfil: nada de "C:\*\..."
        $k = $x.IndexOfAny([char[]]'*?')
        $fixo = if ($k -ge 0) { $x.Substring(0, $x.LastIndexOf('\', $k)) } else { Split-Path $x }
        $okFixo = $false
        foreach ($b in @($env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA)) { if ($b -and ($fixo -ieq $b.TrimEnd('\') -or [ArrumaPC.Nativo]::Dentro($fixo, $b))) { $okFixo = $true } }
        if (-not $okFixo) { Add-Aviso "Cache ignorado no config (fora do perfil): '$t'"; continue }
        foreach ($c in (Expand-CaminhoCuringa $x)) {
            $e = [ArrumaPC.Nativo]::Ver($c)
            if ($null -eq $e -or -not $e.EhPasta -or $e.EhLink) { continue }
            $real = [ArrumaPC.Nativo]::CaminhoReal($c)
            $dentro = $false
            foreach ($b in $bases) { if ($real -and [ArrumaPC.Nativo]::Dentro($real, $b)) { $dentro = $true } }
            if (-not $dentro -or (Split-Path $real -Leaf) -notmatch '(?i)cache' -or $real -match '(?i)\\(\.android|avd|sdk|android sdk)(\\|$)' -or (Test-ContemProtegida $real)) {
                Add-Aviso "Cache recusado por segurança: '$c'"; continue
            }
            if (@($r | Where-Object { $_ -ieq $real }).Count -eq 0) { [void]$r.Add($real) }
        }
    }
    return , $r
}


# ---------- Unreal Engine ----------
# Lixo que a Unreal recria sozinha. Config, Content, Plugins, Source, o .uproject e Saved\Config nunca entram.
# A pasta Build fica de fora de propósito: alguns projetos guardam nela ícones e ajustes de empacotamento.
$script:LixoUnrealSempre = @('DerivedDataCache', '.vs', 'Saved\Autosaves', 'Saved\Collections', 'Saved\Cooked', 'Saved\Crashes', 'Saved\Logs',
    'Saved\MaterialStats', 'Saved\MaterialStatsDebug', 'Saved\Shaders', 'Saved\StagedBuilds', 'Saved\Temp')
# Só em projeto SEM a pasta Source (só Blueprint). Em projeto C++ elas ficam: recompilar pede Visual Studio.
$script:LixoUnrealSemCodigo = @('Binaries', 'Intermediate')
$script:ProcessosUnreal = @('UnrealEditor', 'UnrealEditor-*', 'UE4Editor', 'UE4Editor-*')

function Test-UnrealAberta {
    return [bool](@(Get-Process -ErrorAction SilentlyContinue | Where-Object { $n = $_.ProcessName; @($script:ProcessosUnreal | Where-Object { $n -like $_ }).Count }).Count)
}

function Find-ProjetosUnreal($Cfg) {
    # Pastas com um arquivo .uproject dentro das pastas de projetos do config (no máximo 6 níveis)
    $achados = New-Object Collections.ArrayList
    $rxUproject = [ArrumaPC.Nativo]::Padrao('*.uproject')
    foreach ($raiz in (Resolve-Raizes $Cfg.PastasProjetos $false)) {
        $pilha = New-Object Collections.Stack
        $pilha.Push(@($raiz, 0))
        while ($pilha.Count -gt 0 -and -not (Test-Cancelado)) {
            $dir, $nivel = $pilha.Pop()
            try { $l = [ArrumaPC.Nativo]::Listar($dir) } catch { continue }
            if (@($l | Where-Object { -not $_.EhPasta -and $rxUproject.IsMatch($_.Nome) }).Count) {
                if ($dir -ine $raiz -and @($achados | Where-Object { $_ -ieq $dir }).Count -eq 0) { [void]$achados.Add($dir) }
                continue
            }
            if ($nivel -ge 6) { continue }
            foreach ($e in $l) {
                if (-not $e.EhPasta -or $e.EhLink -or $e.EhSistema -or (Test-Excluido $e $Cfg)) { continue }
                if ($e.Nome -in 'node_modules', '.git', 'Library') { continue }
                $pilha.Push(@($e.Caminho, ($nivel + 1)))
            }
        }
    }
    return , $achados
}

function Get-AlvosUnreal($Cfg) {
    # Subpastas de lixo de cada projeto, já conferidas: existem, não são atalho de pasta e estão DENTRO do projeto
    $alvos = New-Object Collections.ArrayList
    foreach ($proj in (Find-ProjetosUnreal $Cfg)) {
        $projReal = [ArrumaPC.Nativo]::CaminhoReal($proj)
        if (-not $projReal -or (Test-ContemProtegida $projReal)) { continue }
        # Tem código C++ se houver Source no projeto ou em algum plugin dele
        $src = [ArrumaPC.Nativo]::Ver((Join-Path $proj 'Source'))
        $temCodigo = ($null -ne $src -and $src.EhPasta) -or (@(Expand-CaminhoCuringa (Join-Path $proj 'Plugins\*\Source')).Count -gt 0)
        $lista = @($script:LixoUnrealSempre)
        if (-not $temCodigo) { $lista += $script:LixoUnrealSemCodigo }
        foreach ($rel in $lista) {
            $c = Join-Path $proj $rel
            $e = [ArrumaPC.Nativo]::Ver($c)
            if ($null -eq $e -or -not $e.EhPasta -or $e.EhLink) { continue }
            $real = [ArrumaPC.Nativo]::CaminhoReal($c)
            if (-not $real -or -not [ArrumaPC.Nativo]::Dentro($real, $projReal) -or (Test-ContemProtegida $real)) { Add-Aviso "Pasta da Unreal recusada por segurança: '$c'"; continue }
            [void]$alvos.Add([pscustomobject]@{ Projeto = $projReal; Pasta = $real; CPlusPlus = $temCodigo })
        }
        if ($temCodigo) { Write-Registro "Unreal (C++, Binaries e Intermediate mantidas): $proj" } else { Write-Registro "Unreal: $proj" }
    }
    return , $alvos
}

function Get-CachesShaderUnreal {
    # Cache de shaders da Unreal (DDC). UE 5.4+: Zen\Data. Versões antigas: DerivedDataCache. Só dentro do AppData\Local.
    $r = New-Object Collections.ArrayList
    $local = [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Local)
    foreach ($rel in @('UnrealEngine\Common\Zen\Data', 'UnrealEngine\Common\DerivedDataCache')) {
        $c = Join-Path $script:Pastas.Local $rel
        $e = [ArrumaPC.Nativo]::Ver($c)
        if ($null -eq $e -or -not $e.EhPasta -or $e.EhLink) { continue }
        $real = [ArrumaPC.Nativo]::CaminhoReal($c)
        if (-not $real -or -not $local -or -not [ArrumaPC.Nativo]::Dentro($real, $local)) { Add-Aviso "Cache da Unreal recusado por segurança: '$c'"; continue }
        [void]$r.Add($real)
    }
    return , $r
}

function Stop-ZenServer {
    # O zenserver segura o cache aberto. Só fecha se a Unreal NÃO estiver aberta (senão o aluno perde trabalho).
    if (Test-UnrealAberta) { Add-Aviso 'A Unreal está aberta: o cache de shaders não foi limpo. Feche a Unreal e tente de novo.'; return $false }
    foreach ($p in @(Get-Process -Name 'zenserver' -ErrorAction SilentlyContinue)) {
        try { $p.Kill(); [void]$p.WaitForExit(5000); Write-Registro 'zenserver fechado para liberar o cache.' } catch { Write-Registro "Não consegui fechar o zenserver: $($_.Exception.Message)" }
    }
    return $true
}
