# =====================================================================
#  APPS: listar e desinstalar
# =====================================================================
# Regras de segurança:
#  - Nunca usa a tarefa do SYSTEM: app do PC inteiro sempre pede administrador (UAC), uma vez por lote.
#  - O processo administrador só recebe IDENTIFICADORES; ele mesmo relê o comando no HKLM
#    (que aluno não altera) e mostra a lista para confirmar de novo.
#  - Comando vindo do HKCU (que o aluno altera) nunca roda como administrador por esse caminho.
$script:AppsProtegidosPadrao = @('Veyon*', 'LanSchool*', 'Microsoft Edge*', '*WebView*', 'Microsoft Visual C++*', 'Microsoft .NET*',
    'Microsoft Windows Desktop Runtime*', 'Microsoft ASP.NET*', 'Microsoft Update Health*', 'Update for*Windows*',
    'Verificação de integridade*', 'AMD *', 'NVIDIA*', 'Intel*', 'Realtek*', '*Driver*',
    'Microsoft Store', 'Instalador de Aplicativo', 'App Installer', 'Segurança do Windows', 'Configurações')
$script:ChaveUninstall = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'

function Open-ChaveApps([string]$Origem) {
    # HKLM64 | HKLM32 | HKCU  ->  chave "Uninstall" (só leitura)
    $h = if ($Origem -eq 'HKCU') { 'CurrentUser' } else { 'LocalMachine' }
    $v = if ($Origem -eq 'HKLM32') { 'Registry32' } else { 'Registry64' }
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$h, [Microsoft.Win32.RegistryView]$v)
    return $b.OpenSubKey($script:ChaveUninstall)
}

function Get-DadosApp([string]$Origem, [string]$Chave) {
    # Lê uma entrada do registro; $null se não existir (ou seja: app já desinstalado)
    $raiz = Open-ChaveApps $Origem
    if ($null -eq $raiz) { return $null }
    try {
        $k = $raiz.OpenSubKey($Chave)
        if ($null -eq $k) { return $null }
        try {
            $d = @{ Origem = $Origem; Chave = $Chave }
            foreach ($n in 'DisplayName', 'DisplayVersion', 'Publisher', 'UninstallString', 'QuietUninstallString', 'ParentKeyName', 'InstallLocation') { $d[$n] = [string]$k.GetValue($n, '') }
            foreach ($n in 'SystemComponent', 'NoRemove', 'WindowsInstaller', 'EstimatedSize') {
                $x = [long]0; [void][long]::TryParse([string]$k.GetValue($n, 0), [ref]$x); $d[$n] = $x
            }
            return $d
        } finally { $k.Close() }
    } finally { $raiz.Close() }
}

function Split-Comando([string]$Texto) {
    # Separa programa e argumentos. Só aceita programa que exista de verdade. $null se não der.
    $t = [Environment]::ExpandEnvironmentVariables($Texto).Trim()
    if (-not $t) { return $null }
    $sis = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32'
    if ($t -match '^"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $arg = $Matches[2] }
    else {
        # Sem aspas e com espaços (ex.: C:\Program Files\App\un.exe /x): testa cada ".exe" até achar o arquivo
        $exe = $null; $arg = ''
        foreach ($m in [regex]::Matches($t, '(?i)\.(exe|com|bat|cmd)(?=\s|$)')) {
            $fim = $m.Index + $m.Length
            $c = $t.Substring(0, $fim)
            if ($c -notmatch '[\\/]' -or [IO.File]::Exists($c)) { $exe = $c; $arg = $t.Substring($fim).Trim(); break }
        }
        if (-not $exe -and $t -match '^(?i)(msiexec|rundll32)\s+(.*)$') { $exe = "$($Matches[1]).exe"; $arg = $Matches[2] }
    }
    if (-not $exe) { return $null }
    if ($exe -notmatch '[\\/]') {
        # Nome solto: só programas do próprio Windows, para não pegar um .exe qualquer do PATH
        switch -Regex ($exe) {
            '^(?i)msiexec\.exe$|^(?i)rundll32\.exe$' { $exe = Join-Path $sis $exe }
            '^(?i)powershell\.exe$' { $exe = Join-Path $sis 'WindowsPowerShell\v1.0\powershell.exe' }
            default { return $null }
        }
    }
    if ($exe -notmatch '^[A-Za-z]:\\' -or -not [IO.File]::Exists($exe)) { return $null }
    return @{ Arquivo = $exe; Args = $arg }
}

function Test-Nsis([string]$Exe) {
    # Desinstaladores NSIS têm a marca "Nullsoft" no começo do arquivo e aceitam /S (silencioso)
    try {
        $f = [IO.File]::Open($Exe, 'Open', 'Read', 'ReadWrite')
        try {
            $b = New-Object byte[] 524288
            $n = $f.Read($b, 0, $b.Length)
            return ([Text.Encoding]::ASCII.GetString($b, 0, $n).IndexOf('Nullsoft', [StringComparison]::Ordinal) -ge 0)
        } finally { $f.Close() }
    } catch { return $false }
}

function Get-ComandoApp($D) {
    # Escolhe como desinstalar: silencioso quando o instalador permite; senão abre a janela do app
    if ($D.Chave -match '^\{[0-9A-Fa-f-]{36}\}$' -and ($D.WindowsInstaller -eq 1 -or $D.UninstallString -match '(?i)^"?([^"]*\\)?msiexec')) {
        return @{ Arquivo = (Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\msiexec.exe'); Args = "/x $($D.Chave) /qn /norestart REBOOT=ReallySuppress"; Silencioso = $true; Msi = $true }
    }
    if ($D.QuietUninstallString) {
        $c = Split-Comando $D.QuietUninstallString
        if ($c) { return @{ Arquivo = $c.Arquivo; Args = $c.Args; Silencioso = $true; Msi = $false } }
    }
    $c = Split-Comando $D.UninstallString
    if (-not $c) { return $null }
    if ([IO.Path]::GetFileName($c.Arquivo) -match '^(?i)unins\d{3}\.exe$') {
        return @{ Arquivo = $c.Arquivo; Args = "$($c.Args) /VERYSILENT /SUPPRESSMSGBOXES /NORESTART".Trim(); Silencioso = $true; Msi = $false }
    }
    if ([IO.Path]::GetFileName($c.Arquivo) -match '(?i)^un' -and (Test-Nsis $c.Arquivo)) {
        return @{ Arquivo = $c.Arquivo; Args = "$($c.Args) /S".Trim(); Silencioso = $true; Msi = $false }
    }
    return @{ Arquivo = $c.Arquivo; Args = $c.Args; Silencioso = $false; Msi = $false }
}

function Test-AppProtegido([string]$Nome, $Cfg) {
    foreach ($r in $Cfg.RxAppsProtegidos) { if ($r.IsMatch($Nome)) { return $true } }
    return $false
}

function New-AppItem([string]$Id, [string]$Nome, [string]$Detalhe, [string]$Escopo, [bool]$Silencioso, [long]$Bytes, [string]$Motivo) {
    $a = New-Object ArrumaPC.App
    $a.Id = $Id; $a.Nome = $Nome; $a.Escopo = $Escopo; $a.Bytes = $Bytes; $a.Silencioso = $Silencioso
    $a.Detalhe = $Detalhe
    $a.TamanhoTexto = $(if ($Bytes -gt 0) { Format-Tamanho $Bytes } else { '' })
    $a.Inicial = $(if ($Motivo) { '🔒' } else { $Nome.Substring(0, 1).ToUpperInvariant() })
    $a.Pode = -not $Motivo
    $a.Dica = $(if ($Motivo) { $Motivo } elseif ($Silencioso) { 'Desinstala sozinho, sem perguntas.' } else { 'Abre o desinstalador do próprio app: siga a janela dele.' })
    return $a
}

function Get-AppsInstalados($Cfg, [bool]$SoMaquina) {
    $l = New-Object 'Collections.Generic.List[ArrumaPC.App]'
    $origens = if ($SoMaquina) { @('HKLM64', 'HKLM32') } else { @('HKLM64', 'HKLM32', 'HKCU') }
    foreach ($o in $origens) {
        $raiz = Open-ChaveApps $o
        if ($null -eq $raiz) { continue }
        $nomes = $raiz.GetSubKeyNames(); $raiz.Close()
        foreach ($n in $nomes) {
            try {
                $d = Get-DadosApp $o $n
                # Mesmos filtros do "Adicionar ou remover programas" do Windows
                if (-not $d -or -not $d.DisplayName.Trim() -or $d.SystemComponent -eq 1 -or $d.ParentKeyName) { continue }
                if (-not $d.UninstallString -and -not $d.QuietUninstallString -and $d.WindowsInstaller -ne 1) { continue }
                $cmd = Get-ComandoApp $d
                $motivo = ''
                if ($d.NoRemove -eq 1 -or (Test-AppProtegido $d.DisplayName $Cfg)) { $motivo = 'Protegido: não pode ser desinstalado por aqui.' }
                elseif (-not $cmd) { $motivo = 'O desinstalador deste app não foi encontrado no PC.' }
                $det = @()
                $det += $(if ($o -eq 'HKCU') { 'só deste usuário' } else { 'PC inteiro (admin)' })
                if ($cmd -and -not $cmd.Silencioso) { $det += 'abre janela' }
                if ($d.Publisher) { $det += $d.Publisher.Trim() }
                if ($d.DisplayVersion) { $det += $d.DisplayVersion }
                $esc = if ($o -eq 'HKCU') { 'usuario' } else { 'maquina' }
                $l.Add((New-AppItem "$o|$n" $d.DisplayName.Trim() ($det -join '  •  ') $esc ([bool]($cmd -and $cmd.Silencioso)) ($d.EstimatedSize * 1024) $motivo))
            } catch { }
        }
    }
    if (-not $SoMaquina) {
        # Apps da Loja deste usuário que aparecem no Menu Iniciar
        try {
            $iniciar = @{}
            foreach ($s in Get-StartApps) { if ($s.AppID -match '^([^!]+)!') { if (-not $iniciar.ContainsKey($Matches[1])) { $iniciar[$Matches[1]] = $s.Name } } }
            foreach ($p in Get-AppxPackage) {
                if ($p.IsFramework -or $p.NonRemovable -or "$($p.SignatureKind)" -eq 'System' -or -not $iniciar.ContainsKey($p.PackageFamilyName)) { continue }
                $nome = $iniciar[$p.PackageFamilyName]
                $motivo = if ((Test-AppProtegido $nome $Cfg) -or (Test-AppProtegido $p.Name $Cfg)) { 'Protegido: não pode ser desinstalado por aqui.' } else { '' }
                $l.Add((New-AppItem "APPX|$($p.PackageFullName)" $nome "só deste usuário  •  Loja da Microsoft  •  $($p.Version)" 'loja' $true 0 $motivo))
            }
        } catch { Write-Registro "Não consegui listar os apps da Loja: $($_.Exception.Message)" 'aviso' }
    }
    return , $l
}

function Test-AppPresente([string]$Id) {
    $o, $n = $Id -split '\|', 2
    if ($o -eq 'APPX') { return [bool](Get-AppxPackage | Where-Object { $_.PackageFullName -eq $n }) }
    return ($null -ne (Get-DadosApp $o $n))
}

function Wait-Desinstalador($Proc, [string]$Id, [bool]$Silencioso) {
    # Muitos desinstaladores abrem outro processo e fecham o primeiro: acompanha os "filhos" também.
    # Nunca mata processo. Termina quando o app some do registro ou quando nada mais está rodando.
    $limite = (Get-Date).AddMinutes($(if ($Silencioso) { 15 } else { 30 }))
    $familia = @{}; if ($Proc) { $familia[[int]$Proc.Id] = 1 }
    $parado = 0
    while ((Get-Date) -lt $limite) {
        Start-Sleep -Milliseconds 1000
        $vivos = 0
        try {
            $todos = @(Get-CimInstance -ClassName Win32_Process -Property ProcessId, ParentProcessId)
            foreach ($volta in 1..3) { foreach ($p in $todos) { if ($familia.ContainsKey([int]$p.ParentProcessId)) { $familia[[int]$p.ProcessId] = 1 } } }
            foreach ($p in $todos) { if ($familia.ContainsKey([int]$p.ProcessId)) { $vivos++ } }
        } catch { if ($Proc -and -not $Proc.HasExited) { $vivos = 1 } }
        $presente = Test-AppPresente $Id
        if (-not $presente -and $vivos -eq 0) { return 'removido' }
        if (-not $presente) { $parado++; if ($parado -ge 20) { return 'removido' }; continue }   # sumiu; só falta a janela final do app
        if ($vivos -eq 0) { $parado++; if ($parado -ge 12) { return 'ficou' } } else { $parado = 0 }
        if ((Test-Cancelado) -and -not $Silencioso) { return 'cancelado' }
    }
    return 'demorou'
}

function Uninstall-UmApp([string]$Id, $Cfg) {
    # Devolve @{ Nome; Ok; Bytes; Texto }
    $o, $n = $Id -split '\|', 2
    $r = @{ Id = $Id; Nome = $n; Ok = $false; Bytes = [long]0; Texto = '' }
    if ($o -eq 'APPX') {
        $p = Get-AppxPackage | Where-Object { $_.PackageFullName -eq $n }
        if (-not $p) { $r.Texto = 'já não estava instalado'; return $r }
        $s = Get-StartApps | Where-Object { $_.AppID -like "$($p.PackageFamilyName)!*" } | Select-Object -First 1
        if ($s) { $r.Nome = $s.Name }
        if ($p.IsFramework -or $p.NonRemovable -or (Test-AppProtegido $r.Nome $Cfg) -or (Test-AppProtegido $p.Name $Cfg)) { $r.Texto = 'protegido'; return $r }
        Remove-AppxPackage -Package $n -ErrorAction Stop
        $r.Ok = -not (Test-AppPresente $Id)
        $r.Texto = if ($r.Ok) { 'desinstalado' } else { 'continua instalado' }
        return $r
    }
    if ($o -notin 'HKLM64', 'HKLM32', 'HKCU' -or -not $n -or $n -match '[\\]') { $r.Texto = 'identificador inválido'; return $r }
    $d = Get-DadosApp $o $n
    if (-not $d) { $r.Texto = 'já não estava instalado'; return $r }
    $r.Nome = $d.DisplayName.Trim(); $r.Bytes = $d.EstimatedSize * 1024
    if ($d.NoRemove -eq 1 -or $d.SystemComponent -eq 1 -or (Test-AppProtegido $r.Nome $Cfg)) { $r.Texto = 'protegido'; return $r }
    $cmd = Get-ComandoApp $d
    if (-not $cmd) { $r.Texto = 'desinstalador não encontrado'; return $r }
    Write-Registro "Desinstalando $($r.Nome): $($cmd.Arquivo) $($cmd.Args)"

    for ($tentativa = 1; $tentativa -le 4; $tentativa++) {
        $pi = New-Object Diagnostics.ProcessStartInfo
        $pi.FileName = $cmd.Arquivo; $pi.Arguments = $cmd.Args
        $pi.UseShellExecute = $true
        $pi.WorkingDirectory = [Environment]::GetFolderPath('System')
        try { $proc = [Diagnostics.Process]::Start($pi) }
        catch { $r.Texto = "não abriu: $($_.Exception.InnerException.Message)"; return $r }
        $fim = Wait-Desinstalador $proc $Id $cmd.Silencioso
        $codigo = $null; try { if ($proc -and $proc.HasExited) { $codigo = $proc.ExitCode } } catch { }
        # 1618 = outra instalação MSI em andamento: espera e tenta de novo
        if ($cmd.Msi -and $codigo -eq 1618 -and $tentativa -lt 4) { Write-Registro 'Outra instalação em andamento; tentando de novo em 20 s…'; Start-Sleep 20; continue }
        break
    }
    $r.Ok = ($fim -eq 'removido')
    $r.Texto = switch ($fim) {
        'removido' { if ($codigo -in 3010, 1641) { 'desinstalado (pede para reiniciar o PC)' } else { 'desinstalado' } }
        'demorou' { 'ainda estava desinstalando quando desisti de esperar' }
        'cancelado' { 'parei de esperar; a janela do app continua aberta' }
        default { if ($cmd.Msi -and $codigo -in 1602, 1223) { 'cancelado' } elseif ($null -ne $codigo -and $codigo -ne 0) { "continua instalado (código $codigo)" } else { 'continua instalado (cancelado ou recusado pelo app)' } }
    }
    return $r
}

function Get-ScriptElevado {
    # Qual cópia pode rodar como administrador: a protegida; ou a do pendrive se não houver instalação
    $prot = Join-Path $script:Pastas.Protegida 'ArrumaPC.ps1'
    if ([IO.File]::Exists($prot)) { return $prot }
    if ($env:PUBLIC -and [ArrumaPC.Nativo]::Dentro($script:ArquivoScript, $env:PUBLIC)) { throw 'Falta a cópia protegida do ArrumaPC. Rode o Instalar.bat de novo.' }
    return $script:ArquivoScript
}

function ConvertFrom-IdsApps([string[]]$Lista) {
    # Lê os identificadores da linha de comando. Só aceita apps do PC inteiro (HKLM).
    for ($i = 0; $i -lt $Lista.Count - 1; $i++) {
        if ($Lista[$i] -ieq '/apps-admin') {
            $t = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Lista[$i + 1]))
            return [string[]]@($t -split "`n" | Where-Object { $_ -match '^HKLM(32|64)\|[^\\|]+$' })
        }
    }
    return [string[]]@()
}

function Invoke-AppsElevado($Ids) {
    # Abre UMA janela de administrador para todos os apps do PC inteiro e espera ela fechar
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((@($Ids) -join "`n")))
    if ($b64.Length -gt 7000) { throw 'Muitos apps de uma vez. Selecione menos e repita.' }
    $sc = Get-ScriptElevado
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $pi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$sc`" /apps-admin $b64"
    $pi.UseShellExecute = $true; $pi.Verb = 'runas'; $pi.WindowStyle = 'Hidden'
    try { $p = [Diagnostics.Process]::Start($pi) } catch { throw 'O pedido de administrador foi recusado. Nenhum app do PC inteiro foi desinstalado.' }
    while ($p -and -not $p.HasExited) { Start-Sleep -Milliseconds 500; if (Test-Cancelado) { return } }
}

function Invoke-TrabalhoApps([string]$Etapa, $Ids, $Fila, $Sinal, [bool]$SoMaquina) {
    # Etapa: apps-listar | apps-desinstalar
    New-Contexto $Fila $false $Sinal
    $fim = @{ Tipo = 'fim'; Etapa = $Etapa; Ok = $false; Apps = $null; Resultados = @(); Plano = $null; Dados = $null; Resumo = $script:Ctx.Resumo; Log = ''; Erro = '' }
    try {
        Initialize-Nativo
        Initialize-Pastas
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        if ($Etapa -eq 'apps-desinstalar') {
            $script:Trava = $null
            if (-not (Enter-Exclusivo 'Local\ArrumaPC-Apps')) { throw 'Já existe uma desinstalação em andamento. Espere terminar.' }
            Open-Log 'desinstalação de apps'
            $fim.Log = $script:Ctx.ArquivoLog
            $admin = Test-Admin
            $todos = @($Ids)
            $aqui = @($todos | Where-Object { $admin -or $_ -notmatch '^HKLM' })
            if ($SoMaquina) { $aqui = @($todos | Where-Object { $_ -match '^HKLM' }) }
            $pc = @(if (-not $admin) { $todos | Where-Object { $_ -match '^HKLM' } })
            $res = New-Object Collections.ArrayList
            $n = 0
            foreach ($id in $aqui) {
                if (Test-Cancelado) { Write-Registro 'Cancelado: os próximos apps não foram desinstalados.'; break }
                $n++
                $d = $null; $o, $c = $id -split '\|', 2
                if ($o -ne 'APPX') { $d = Get-DadosApp $o $c }
                Send-Interface @{ Tipo = 'etapa'; Texto = "($n de $($todos.Count)) Desinstalando $(if ($d) { $d.DisplayName } else { $c })…" }
                try { $r = Uninstall-UmApp $id $cfg }
                catch { $r = @{ Id = $id; Nome = $c; Ok = $false; Bytes = [long]0; Texto = $_.Exception.Message } }
                [void]$res.Add($r)
                Write-Registro "$(if ($r.Ok) { '✔' } else { '✖' }) $($r.Nome): $($r.Texto)"
                Send-Interface @{ Tipo = 'progresso'; Valor = $n; Maximo = $todos.Count }
            }
            Exit-Exclusivo     # a janela de administrador usa a mesma trava
            if ($pc.Count -and -not (Test-Cancelado)) {
                $antes = @{}
                foreach ($id in $pc) { $o, $c = $id -split '\|', 2; $antes[$id] = Get-DadosApp $o $c }
                Send-Interface @{ Tipo = 'etapa'; Texto = 'Continue na janela de administrador…' }
                $erro = ''
                try { Invoke-AppsElevado $pc } catch { $erro = $_.Exception.Message; Write-Registro "✖ $erro" }
                foreach ($id in $pc) {
                    $a = $antes[$id]; if (-not $a) { continue }
                    $saiu = -not (Test-AppPresente $id)
                    $texto = if ($saiu) { 'desinstalado' } elseif ($erro) { 'pedido de administrador recusado' } else { 'continua instalado' }
                    [void]$res.Add(@{ Id = $id; Nome = $a.DisplayName; Ok = $saiu; Bytes = ($a.EstimatedSize * 1024); Texto = $texto })
                    Write-Registro "$(if ($saiu) { '✔' } else { '✖' }) $($a.DisplayName): $texto"
                }
            }
            $fim.Resultados = $res
            $b = [long]0; foreach ($r in $res) { if ($r.Ok) { $b += $r.Bytes } }
            Write-Registro "RESUMO: $(@($res | Where-Object { $_.Ok }).Count) de $($todos.Count) apps desinstalados (≈ $(Format-Tamanho $b))"
        }
        Send-Interface @{ Tipo = 'etapa'; Texto = 'Lendo os apps do PC…' }
        $fim.Apps = Get-AppsInstalados $cfg $SoMaquina
        $fim.Ok = $true
    } catch {
        $fim.Erro = $_.Exception.Message
        Write-Registro "✖ $($_.Exception.Message)" 'erro'
    } finally { Exit-Exclusivo; Close-Log }
    $Fila.Enqueue($fim)
}

