# =====================================================================
#  MANUTENÇÃO: drivers, reparo do Windows e atualização do app
# =====================================================================

# ---------- 1. Drivers ----------
function Get-Hardware {
    # Principais dispositivos com o driver atual
    $classes = [ordered]@{ DISPLAY = 'Vídeo'; NET = 'Rede'; MEDIA = 'Áudio'; MOUSE = 'Mouse'; KEYBOARD = 'Teclado'; SYSTEM = 'Chipset' }
    $l = New-Object 'Collections.Generic.List[ArrumaPC.App]'
    $todos = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName -and $_.DeviceClass })
    foreach ($c in $classes.Keys) {
        $vistos = @{}
        foreach ($d in ($todos | Where-Object { $_.DeviceClass -eq $c })) {
            if ($c -eq 'NET' -and $d.DeviceName -match '(?i)WAN Miniport|Virtual|Kernel Debug|Bluetooth Device|Microsoft Wi-Fi Direct|Loopback|TAP-|VPN') { continue }
            if ($c -eq 'SYSTEM' -and $d.DeviceName -notmatch '(?i)chipset|SMBus|LPC|PCI Express Root (Port|Complex)|Host Bridge|Management Engine|GPIO') { continue }
            $k = "$($d.DeviceName)|$($d.DriverVersion)"
            if ($vistos.ContainsKey($k) -or $vistos.Count -ge 4) { continue }
            $vistos[$k] = 1
            $a = New-Object ArrumaPC.App
            $a.Id = [string]$d.DeviceID; $a.Nome = $d.DeviceName; $a.Escopo = $c
            $dt = try { ([DateTime]$d.DriverDate).ToString('dd/MM/yyyy') } catch { 'sem data' }
            $a.Detalhe = "$($classes[$c])  •  versão $($d.DriverVersion)  •  $dt  •  $($d.Manufacturer)"
            $a.Inicial = $classes[$c].Substring(0, 1)
            $l.Add($a)
        }
    }
    return , $l
}

function Get-SiteDriver([string]$Nome, [string]$Detalhe) {
    # Página oficial do fabricante da placa de vídeo (endereços fixos)
    $t = "$Nome $Detalhe"
    if ($t -match '(?i)nvidia|geforce|quadro') { return @{ Nome = 'NVIDIA'; Url = 'https://www.nvidia.com/Download/index.aspx' } }
    if ($t -match '(?i)\bamd\b|radeon|advanced micro') { return @{ Nome = 'AMD'; Url = 'https://www.amd.com/en/support' } }
    if ($t -match '(?i)intel') { return @{ Nome = 'Intel'; Url = 'https://www.intel.com/content/www/us/en/download-center/home.html' } }
    return $null
}

function Search-DriversWU {
    $s = New-Object -ComObject Microsoft.Update.Session
    $b = $s.CreateUpdateSearcher()
    try { $r = $b.Search("IsInstalled=0 and Type='Driver'") }
    catch { throw "O Windows Update não respondeu ($($_.Exception.Message.Trim())). Pode estar desligado por política ou sem internet." }
    return @{ Sessao = $s; Achados = @($r.Updates) }
}

function Get-MotivoDriverBloqueado($Update, $Cfg) {
    # '' = pode instalar; senão o motivo. Confere o título e os dados do fabricante (config: driversBloqueados).
    if ($null -eq $Cfg -or -not @($Cfg.DriversBloqueados).Count) { return '' }
    $textos = @([string]$Update.Title, [string]$Update.DriverManufacturer, [string]$Update.DriverModel, [string]$Update.DriverProvider) | Where-Object { $_ }
    foreach ($b in $Cfg.DriversBloqueados) { foreach ($t in $textos) { if ($b.Rx.IsMatch($t)) { return $b.Motivo } } }
    return ''
}

function Get-DriversWU($Cfg = $null) {
    $l = New-Object 'Collections.Generic.List[ArrumaPC.App]'
    $presos = New-Object 'Collections.Generic.List[ArrumaPC.App]'
    foreach ($u in (Search-DriversWU).Achados) {
        $a = New-Object ArrumaPC.App
        $a.Id = [string]$u.Identity.UpdateID; $a.Nome = [string]$u.Title; $a.Pode = $true; $a.Inicial = '↑'
        $dt = try { ([DateTime]$u.DriverVerDate).ToString('dd/MM/yyyy') } catch { '' }
        $a.Detalhe = (@([string]$u.DriverManufacturer, [string]$u.DriverClass, $dt) | Where-Object { $_ }) -join '  •  '
        $a.Bytes = [long]$u.MaxDownloadSize
        $a.TamanhoTexto = $(if ($a.Bytes) { Format-Tamanho $a.Bytes } else { '' })
        $a.Dica = 'Marque para instalar pelo Windows Update.'
        $motivo = Get-MotivoDriverBloqueado $u $Cfg
        if ($motivo) {
            # Aparece na lista, mas não dá para marcar: assim ninguém estranha "sumiu um driver"
            $a.Pode = $false; $a.Inicial = '🔒'; $a.TamanhoTexto = ''
            $a.Detalhe = "Bloqueado de propósito: $motivo"
            $a.Dica = "Este driver não será atualizado. $motivo (lista driversBloqueados no config.json)"
            $presos.Add($a); continue
        }
        $l.Add($a)
    }
    $l.AddRange($presos)
    return , $l
}

function Install-DriversWU($Ids, $Cfg = $null) {
    # Roda como admin/SYSTEM. Só instala o que o PRÓPRIO Windows Update oferecer com esses IDs.
    $t = New-TotalSistema
    if (-not @($Ids).Count) { $t.texto = 'nenhum driver escolhido'; return $t }
    Send-Progresso 'Consultando o Windows Update…'
    $w = Search-DriversWU
    $lista = @($w.Achados | Where-Object { [string]$_.Identity.UpdateID -in @($Ids) })
    # Conferência de novo aqui (processo de admin): driver bloqueado nunca é instalado, mesmo se pedirem
    $lista = @($lista | Where-Object { $m = Get-MotivoDriverBloqueado $_ $Cfg; if ($m) { Write-Registro "Driver bloqueado, não instalado: $($_.Title) ($m)" }; -not $m })
    $reiniciar = $false; $n = 0
    foreach ($u in $lista) {
        $n++
        Send-Progresso "($n de $($lista.Count)) Instalando $($u.Title)…" ([int](100 * ($n - 1) / $lista.Count))
        try {
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            $col = New-Object -ComObject Microsoft.Update.UpdateColl
            [void]$col.Add($u)
            $d = $w.Sessao.CreateUpdateDownloader(); $d.Updates = $col; [void]$d.Download()
            $i = $w.Sessao.CreateUpdateInstaller(); $i.Updates = $col
            $r = $i.Install()
            if ($r.RebootRequired) { $reiniciar = $true }
            if ($r.ResultCode -in 2, 3) { $t.itens++; Write-Registro "✔ Driver instalado: $($u.Title)" }
            else { $t.pulados++; Write-Registro "✖ Driver não instalou (código $($r.ResultCode)): $($u.Title)" }
        } catch { $t.pulados++; Write-Registro "✖ $($u.Title): $($_.Exception.Message)" }
    }
    $t.texto = "Instalados: $($t.itens) de $(@($Ids).Count)." + $(if ($reiniciar) { ' Reinicie o PC para terminar.' })
    return $t
}

# ---------- 2. Reparo do Windows ----------
function Invoke-ReparoRapido {
    # Sem admin, alguns segundos. Cada passo é independente.
    $r = New-Object Collections.ArrayList
    $nota = { param($t) [void]$r.Add($t); Write-Registro $t }

    Send-Progresso 'Soltando teclas presas…' 10
    $presas = [ArrumaPC.Teclado]::Presas()
    [ArrumaPC.Teclado]::Soltar()
    & $nota "Teclas modificadoras soltas$(if ($presas) { " (havia $presas presas)" })"

    Send-Progresso 'Verificando bloqueios da tecla Windows…' 25
    $chaves = @(
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer', 'NoWinKeys'),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer', 'DisabledHotkeys'),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'DisabledHotkeys'))
    $achou = 0
    foreach ($c in $chaves) {
        $p = Get-ItemProperty -LiteralPath $c[0] -Name $c[1] -ErrorAction SilentlyContinue
        if ($null -eq $p) { continue }
        $achou++
        try { Remove-ItemProperty -LiteralPath $c[0] -Name $c[1] -ErrorAction Stop; & $nota "Bloqueio removido: $($c[1]) (valor era '$($p.($c[1]))')" }
        catch { & $nota "Bloqueio encontrado, mas protegido por política: $($c[1])" }
    }
    if (-not $achou) { & $nota 'Nenhum bloqueio da tecla Windows no seu usuário' }
    $map = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout' -Name 'Scancode Map' -ErrorAction SilentlyContinue
    if ($map) { & $nota 'Atenção: há um remapeamento de teclas no sistema (Scancode Map); só um administrador pode remover' }

    Send-Progresso 'Teclas de Aderência, Filtragem e Alternância…' 45
    $nomes = 'Aderência', 'Filtragem', 'Alternância'
    for ($i = 0; $i -le 2; $i++) {
        if ([ArrumaPC.Teclado]::Flags($i) -band 5) { if ([ArrumaPC.Teclado]::Desligar($i)) { & $nota "Teclas de $($nomes[$i]): desligadas" } }
    }

    Send-Progresso 'Reiniciando a entrada de texto (ctfmon)…' 60
    try {
        $sess = [Diagnostics.Process]::GetCurrentProcess().SessionId
        Get-Process ctfmon -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess } | ForEach-Object { try { $_.Kill(); [void]$_.WaitForExit(3000) } catch { } }
        Start-Sleep -Milliseconds 500
        if (-not @(Get-Process ctfmon -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess }).Count) { Start-Process "$env:SystemRoot\System32\ctfmon.exe" }
        & $nota 'Entrada de texto (ctfmon) reiniciada'
    } catch { & $nota "ctfmon: $($_.Exception.Message)" }

    Send-Progresso 'Reiniciando o Explorer…' 80
    try {
        $sess = [Diagnostics.Process]::GetCurrentProcess().SessionId
        $ex = @(Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess })
        foreach ($p in $ex) { try { $p.Kill(); [void]$p.WaitForExit(4000) } catch { } }
        # O Windows costuma reabrir sozinho; se não reabrir em 6 s, abrimos nós
        $ate = (Get-Date).AddSeconds(6)
        while ((Get-Date) -lt $ate -and -not @(Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess }).Count) { Start-Sleep -Milliseconds 300 }
        if (-not @(Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess }).Count) { Start-Process "$env:SystemRoot\explorer.exe" }
        & $nota 'Explorer reiniciado'
    } catch { & $nota "Explorer: $($_.Exception.Message)" }
    Send-Progresso 'Pronto.' 100
    [void]$r.Add('Dica: alguns teclados gamer têm uma tecla que trava o botão Windows (ícone de cadeado ou "Win Lock").')
    return , $r
}

function Invoke-ComandoComProgresso([string]$Exe, [string]$Argumentos, [string]$Titulo, [Text.Encoding]$Codificacao) {
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = $Exe; $pi.Arguments = $Argumentos
    $pi.UseShellExecute = $false; $pi.CreateNoWindow = $true; $pi.RedirectStandardOutput = $true
    $pi.StandardOutputEncoding = $Codificacao
    $p = [Diagnostics.Process]::Start($pi)
    $ultima = ''; $quando = [DateTime]::MinValue
    while ($null -ne ($l = $p.StandardOutput.ReadLine())) {
        $l = ($l -replace "[`0\b]", '').Trim()
        if (-not $l) { continue }
        if ($l -match '(\d{1,3})([.,]\d+)?\s*%') {
            if (((Get-Date) - $quando).TotalSeconds -ge 2) { $quando = Get-Date; Send-Progresso "$Titulo $($Matches[1])%" ([int]$Matches[1]) }
        } else { $ultima = $l }
    }
    $p.WaitForExit()
    return @{ Codigo = $p.ExitCode; Texto = $ultima }
}

function Invoke-ReparoProfundo {
    # Admin/SYSTEM. Comandos FIXOS: DISM e depois SFC.
    $t = New-TotalSistema
    $sys = [Environment]::GetFolderPath('System')
    Send-Progresso 'Reparando a imagem do Windows (DISM)…' 0
    $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
    $d = Invoke-ComandoComProgresso "$sys\Dism.exe" '/Online /Cleanup-Image /RestoreHealth' 'DISM:' $oem
    Write-Registro "DISM terminou (código $($d.Codigo)): $($d.Texto)"
    Send-Progresso 'Verificando os arquivos do sistema (SFC)…' 0
    $s = Invoke-ComandoComProgresso "$sys\sfc.exe" '/scannow' 'SFC:' ([Text.Encoding]::Unicode)
    Write-Registro "SFC terminou (código $($s.Codigo)): $($s.Texto)"
    $t.ok = ($d.Codigo -in 0, 3010 -and $s.Codigo -eq 0)
    $t.texto = "DISM: $(if ($d.Codigo -in 0, 3010) { 'ok' } else { "falhou (código $($d.Codigo))" }). SFC: $(if ($s.Texto) { $s.Texto } else { "código $($s.Codigo)" })"
    return $t
}

# ---------- 3. Atualizar o app ----------
function Get-VersaoLocal {
    try { return [version][string]([IO.File]::ReadAllText((Join-Path $script:PastaScript 'version.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).versao } catch { return [version]'0.0' }
}

function Get-DestinosAtualizacao {
    # Onde a atualização será aplicada e se isso exige administrador
    $prot = $script:Pastas.Protegida
    $inst = Join-Path $prot 'instalacao.json'
    if ([IO.File]::Exists($inst)) {
        $dest = [string]([IO.File]::ReadAllText($inst) | ConvertFrom-Json).destino
        if ($script:PastaScript -ieq $prot -or $script:PastaScript -ieq $dest) { return @{ Pastas = [string[]]@($prot, $dest); Admin = $true } }
    }
    return @{ Pastas = [string[]]@($script:PastaScript); Admin = $false }
}

function Get-ReleaseGitHub($Cfg) {
    if (-not $Cfg.GitHub) { throw 'O repositório do GitHub não está no config.json. Preencha "github": "usuario/ArrumaPC" ou atualize por arquivo .zip.' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    try { $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$($Cfg.GitHub)/releases/latest" -UserAgent 'ArrumaPC' -TimeoutSec 25 }
    catch {
        $cod = 0; try { $cod = [int]$_.Exception.Response.StatusCode } catch { }
        if ($cod -eq 404) { throw "O repositório '$($Cfg.GitHub)' não existe ou ainda não tem nenhuma release." }
        throw 'Não consegui falar com o GitHub. A rede da escola pode estar bloqueando. Use a atualização por arquivo .zip (pendrive ou rede).'
    }
    $v = ([string]$r.tag_name) -replace '^[vV]', ''
    if ($v -notmatch '^\d+\.\d+(\.\d+){0,2}$') { throw "A release do GitHub tem uma versão inválida: '$($r.tag_name)'." }
    # Prefere os nomes versionados da release; mantém compatibilidade com pacotes antigos.
    $zip = @($r.assets | Where-Object { $_.name -eq "ArrumaPC-$v.zip" })[0]
    if (-not $zip) { $zip = @($r.assets | Where-Object { $_.name -eq 'ArrumaPC.zip' })[0] }
    $sha = @($r.assets | Where-Object { $_.name -eq "ArrumaPC-$v.zip.sha256" })[0]
    if (-not $sha) { $sha = @($r.assets | Where-Object { $_.name -eq 'ArrumaPC.zip.sha256' -or $_.name -eq 'ArrumaPC.sha256' })[0] }
    if (-not $zip) { throw "A release do GitHub não tem ArrumaPC-$v.zip nem o pacote legado ArrumaPC.zip." }
    foreach ($x in @($zip, $sha)) { if ($x -and $x.browser_download_url -notmatch '^https://github\.com/') { throw 'A release aponta para um endereço inesperado.' } }
    return @{ Versao = [version]$v; Notas = [string]$r.body; Zip = [string]$zip.browser_download_url; Sha = $(if ($sha) { [string]$sha.browser_download_url } else { '' }) }
}

function Save-Release($Rel, [string]$Pasta) {
    # Baixa o zip e, se houver .sha256, confere antes de usar
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    [void][IO.Directory]::CreateDirectory($Pasta)
    $arq = Join-Path $Pasta 'ArrumaPC.zip'
    Invoke-WebRequest -Uri $Rel.Zip -OutFile $arq -UseBasicParsing -UserAgent 'ArrumaPC' -TimeoutSec 180
    if ($Rel.Sha) {
        $txt = Join-Path $Pasta 'ArrumaPC.zip.sha256'
        Invoke-WebRequest -Uri $Rel.Sha -OutFile $txt -UseBasicParsing -UserAgent 'ArrumaPC' -TimeoutSec 60
        if ([IO.File]::ReadAllText($txt) -notmatch '\b([0-9A-Fa-f]{64})\b') { throw 'O arquivo .sha256 da release está ilegível.' }
        if ((Get-FileHash -LiteralPath $arq -Algorithm SHA256).Hash -ine $Matches[1]) { throw 'O download não confere com o .sha256. Nada foi alterado.' }
        Write-Registro 'SHA-256 conferido.'
    } else { Write-Registro 'A release não tem .sha256; segui só com o HTTPS.' 'aviso' }
    return $arq
}

function Update-PeloGitHubProtegido($Cfg) {
    # SYSTEM/admin: o repositório vem do config PROTEGIDO (Program Files), nunca do pedido do usuário
    $t = New-TotalSistema
    $rel = Get-ReleaseGitHub $Cfg
    if ($rel.Versao -le (Get-VersaoLocal)) { $t.texto = "Já está na versão mais nova ($(Get-VersaoLocal))."; return $t }
    $pasta = Join-Path $script:Pastas.Protegida ('estado\atualizar-' + [guid]::NewGuid().ToString('N'))
    try {
        Send-Progresso "Baixando a versão $($rel.Versao)…"
        $zip = Save-Release $rel $pasta
        . (Join-Path $script:PastaScript 'Atualizador.ps1') -SomenteFuncoes
        $v = Expand-ZipArruma $zip (Join-Path $pasta 'novo')
        Send-Progresso "Aplicando a versão $v…"
        [void](Install-Pacote (Join-Path $pasta 'novo') (Get-DestinosAtualizacao).Pastas)
        $t.itens = 1; $t.texto = "Atualizado para a versão $v."
    } finally { try { [IO.Directory]::Delete($pasta, $true) } catch { } }
    return $t
}

function Invoke-AtualizarGitHub($Cfg) {
    # Devolve @{ Texto; Fechar }  (Fechar = o app precisa sair para o atualizador trabalhar)
    $d = Get-DestinosAtualizacao
    if ($d.Admin) {
        $s = Invoke-ParteSistema $Cfg ([string[]]@('atualizar-app')) $false @() 600
        if (-not $s) { throw 'A tarefa do sistema não atualizou o app. Rode o Instalar.bat da versão nova pelo pendrive.' }
        $x = $s.'atualizar-app'
        if (-not $x.ok) { throw $x.texto }
        return @{ Texto = $x.texto; Fechar = $false; Reabrir = [bool]$x.itens }
    }
    $rel = Get-ReleaseGitHub $Cfg
    if ($rel.Versao -le (Get-VersaoLocal)) { return @{ Texto = "Já está na versão mais nova ($(Get-VersaoLocal))."; Fechar = $false } }
    $zip = Save-Release $rel (Join-Path $env:TEMP ('ArrumaPC-baixado-' + [guid]::NewGuid().ToString('N')))
    return (Start-Atualizador $zip $d)
}

function Start-Atualizador([string]$Zip, $Destinos, [bool]$Reabrir = $true) {
    # Dispara o Atualizador.ps1 em processo separado. Com administrador quando o app está instalado.
    if ($Destinos.Admin -and -not (Test-Admin)) {
        $sc = Join-Path $script:Pastas.Protegida 'Atualizador.ps1'     # cópia que aluno não altera
        if (-not [IO.File]::Exists($sc)) { throw 'Falta a cópia protegida do atualizador. Rode o Instalar.bat de novo.' }
    } else {
        $sc = Join-Path $env:TEMP ('Atualizador-' + [guid]::NewGuid().ToString('N') + '.ps1')
        [IO.File]::Copy((Join-Path $script:PastaScript 'Atualizador.ps1'), $sc)
    }
    foreach ($x in @($Zip, $script:PastaScript) + $Destinos.Pastas) { if ($x -match '"') { throw 'Caminho com aspas não é aceito.' } }
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $pi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$sc`" -Zip `"$Zip`" -Destinos `"$($Destinos.Pastas -join '|')`" -Esperar $PID" + $(if ($Reabrir) { " -Reabrir `"$(Join-Path $script:PastaScript 'ArrumaPC.bat')`"" })
    $pi.UseShellExecute = $true; $pi.WindowStyle = 'Hidden'
    if ($Destinos.Admin -and -not (Test-Admin)) { $pi.Verb = 'runas' }
    try { [void][Diagnostics.Process]::Start($pi) } catch { throw 'O pedido de administrador foi recusado. Nada foi alterado.' }
    return @{ Texto = 'O atualizador foi iniciado.'; Fechar = $true }
}

function Invoke-AtualizarArquivo([string]$Zip) {
    # Confere o zip ANTES de fechar o app
    $tmp = Join-Path $env:TEMP ('ArrumaPC-ver-' + [guid]::NewGuid().ToString('N'))
    try {
        . (Join-Path $script:PastaScript 'Atualizador.ps1') -SomenteFuncoes
        $v = Expand-ZipArruma $Zip $tmp
    } finally { if ([IO.Directory]::Exists($tmp)) { [IO.Directory]::Delete($tmp, $true) } }
    Write-Registro "Pacote válido: versão $v"
    return (Start-Atualizador $Zip (Get-DestinosAtualizacao))
}

function Invoke-AtualizarComando([string]$Zip, $Cfg) {
    # ArrumaPC.bat /atualizar [zip]  (sem interface, sem UAC)
    $d = Get-DestinosAtualizacao
    if (-not $Zip) {
        if ($d.Admin) { return (Invoke-AtualizarGitHub $Cfg).Texto }
        $rel = Get-ReleaseGitHub $Cfg
        if ($rel.Versao -le (Get-VersaoLocal)) { return "Já está na versão mais nova ($(Get-VersaoLocal))." }
        $tmp = Join-Path $env:TEMP ('ArrumaPC-baixado-' + [guid]::NewGuid().ToString('N'))
        $Zip = Save-Release $rel $tmp
    } elseif ($d.Admin -and -not (Test-Admin)) {
        # Se um usuário comum pudesse mandar o SYSTEM aplicar um zip qualquer, um aluno viraria administrador
        throw 'Atualizar por arquivo um ArrumaPC instalado precisa de administrador. Use /atualizar (GitHub) ou rode o Instalar.bat da versão nova.'
    }
    $novo = Join-Path $(if ($d.Admin) { Join-Path $script:Pastas.Protegida 'estado' } else { $env:TEMP }) ('ArrumaPC-novo-' + [guid]::NewGuid().ToString('N'))
    try {
        [void][IO.Directory]::CreateDirectory($novo)
        $copia = Join-Path $novo 'pacote.zip'
        [IO.File]::Copy($Zip, $copia)
        . (Join-Path $script:PastaScript 'Atualizador.ps1') -SomenteFuncoes
        $v = Expand-ZipArruma $copia (Join-Path $novo 'x')
        [void](Install-Pacote (Join-Path $novo 'x') $d.Pastas)
        return "Atualizado para a versão $v."
    } finally { try { [IO.Directory]::Delete($novo, $true) } catch { } }
}
