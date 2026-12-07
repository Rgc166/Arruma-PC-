# =====================================================================
#  INSTALAR / DESINSTALAR (precisam de admin)
# =====================================================================
# Imagens do guia rápido (botão ?): só nomes simples .png dentro de ajuda\
$script:ArquivosAjuda = @(if ([IO.Directory]::Exists((Join-Path $script:PastaScript 'ajuda'))) {
        [IO.Directory]::GetFiles((Join-Path $script:PastaScript 'ajuda'), '*.png') | ForEach-Object { 'ajuda\' + [IO.Path]::GetFileName($_) } | Where-Object { $_ -match '^ajuda\\[A-Za-z0-9_-]{1,40}\.png$' }
    })
$script:ArquivosUso = @('ArrumaPC.bat', 'ArrumaPC.ps1', 'Atualizador.ps1', 'config.json', 'version.json', 'README.md') + @($script:Modulos | ForEach-Object { "modulos\$_.ps1" }) + $script:ArquivosAjuda
$script:ArquivosTodos = $script:ArquivosUso + @('Instalar.bat', 'Desinstalar.bat')
$script:LnkMenu = Join-Path ([Environment]::GetFolderPath('CommonPrograms')) 'Arruma PC.lnk'

function Get-XmlTarefa([string]$Modo, [bool]$Diaria = $false) {
    # Diária: hora sorteada, para os PCs não consultarem o GitHub todos juntos
    $gatilho = $(if ($Diaria) { '<Triggers><CalendarTrigger><StartBoundary>2026-01-01T08:00:00</StartBoundary><Enabled>true</Enabled><RandomDelay>PT4H</RandomDelay><ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay></CalendarTrigger></Triggers>' } else { '<Triggers/>' })
    $ps = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sc = Join-Path $env:ProgramFiles 'ArrumaPC\ArrumaPC.ps1'
    return @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Author>ArrumaPC</Author><Description>Parte do sistema do ArrumaPC. Alvos fixos, sem parametros.</Description></RegistrationInfo>
  $gatilho
  <Principals><Principal id="P"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>$(([string]$Diaria).ToLowerInvariant())</StartWhenAvailable>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>true</Enabled><Hidden>true</Hidden>
    <ExecutionTimeLimit>PT2H</ExecutionTimeLimit>
  </Settings>
  <Actions Context="P"><Exec><Command>$ps</Command>
    <Arguments>-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "$sc" $Modo</Arguments></Exec></Actions>
</Task>
"@
}
# SYSTEM e Administradores: tudo. Usuários comuns: só ler e EXECUTAR (não alterar).
$script:SddlTarefa = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;BU)'
# Atualização diária: alunos não disparam
$script:TarefaAtualizar = 'ArrumaPC-Atualizar'
$script:SddlAtualizar = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)'

function Get-DestinoInstalacao([string]$Texto) {
    $d = Resolve-Pasta $Texto
    if (-not $d -or $d -notmatch '\\ArrumaPC[^\\]*$') { throw "pastaInstalacao inválida no config (o nome da última pasta precisa começar com ArrumaPC): '$Texto'" }
    foreach ($x in @($script:Pastas.Windows, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($x -and [ArrumaPC.Nativo]::Dentro($d, $x)) { throw "pastaInstalacao não pode ficar em '$x'" }
    }
    foreach ($x in @($d, (Join-Path $d 'logs'), (Join-Path $d 'modulos'), (Join-Path $d 'backup'))) {
        $e = [ArrumaPC.Nativo]::Ver($x)
        if ($e -and $e.EhLink) { throw "'$x' é um atalho de pasta (junction). Apague-o antes de instalar." }
    }
    return $d
}

function Invoke-Icacls([string[]]$Parametros) {
    $saida = & "$env:SystemRoot\System32\icacls.exe" @Parametros
    if ($LASTEXITCODE -ne 0) { throw "icacls falhou ($LASTEXITCODE): $($saida -join ' ')" }
}

function Initialize-PastaPedido {
    # C:\ProgramData\ArrumaPC: usuários só podem LER a pasta e ESCREVER no pedido.json (que já existe).
    # Não podem criar, apagar nem trocar arquivos ali, então o SYSTEM nunca lê um link plantado.
    $pasta = Split-Path $script:Pastas.Pedido
    $e = [ArrumaPC.Nativo]::Ver($pasta)
    if ($e) {
        if ($e.EhLink -or -not $e.EhPasta) { throw "'$pasta' é um atalho ou arquivo. Apague-o antes de instalar." }
        $dono = [IO.Directory]::GetAccessControl($pasta).GetOwner([Security.Principal.SecurityIdentifier]).Value
        if ($dono -notin 'S-1-5-32-544', 'S-1-5-18' -and $dono -notlike 'S-1-5-21-*-500') {
            # Alguém criou a pasta antes: só aceita se estiver vazia
            if ([ArrumaPC.Nativo]::Listar($pasta).Count) { throw "'$pasta' já existia e não foi criada por um administrador. Apague-a e rode de novo." }
        }
    }
    [void][IO.Directory]::CreateDirectory($pasta)
    Invoke-Icacls @($pasta, '/setowner', '*S-1-5-32-544', '/Q')
    Invoke-Icacls @($pasta, '/reset', '/Q')
    Invoke-Icacls @($pasta, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', '*S-1-5-32-545:(OI)(CI)RX', '/Q')
    $arq = $script:Pastas.Pedido
    $v = [ArrumaPC.Nativo]::Ver($arq)
    if ($v) { [IO.File]::Delete($arq) }
    [IO.File]::WriteAllText($arq, '{}')
    Invoke-Icacls @($arq, '/setowner', '*S-1-5-32-544', '/Q')
    Invoke-Icacls @($arq, '/inheritance:r', '/grant:r', '*S-1-5-18:F', '*S-1-5-32-544:F', '*S-1-5-32-545:(R,W)', '/Q')
}

function Install-ArrumaPC {
    if (-not (Test-Admin)) { throw 'Precisa ser administrador.' }
    Initialize-Nativo; Initialize-Pastas
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $dest = Get-DestinoInstalacao $cfg.PastaInstalacao
    $prot = $script:Pastas.Protegida
    # A pasta Pública pode ter sido alterada por um aluno: nunca promover os arquivos dela a SYSTEM
    if ($script:PastaScript -ieq $dest) { throw "Rode o Instalar.bat pelo pendrive (ou de '$prot'), não de '$dest'." }

    Write-Host "`n  Instalando o ArrumaPC…`n"
    # 1) Cópia protegida (só admin escreve): é ela que o SYSTEM executa
    [void][IO.Directory]::CreateDirectory($prot)
    if ($script:PastaScript -ine $prot) {
        [void][IO.Directory]::CreateDirectory((Join-Path $prot 'modulos'))
        [void][IO.Directory]::CreateDirectory((Join-Path $prot 'ajuda'))
        foreach ($f in $script:ArquivosTodos) { Copy-Item -LiteralPath (Join-Path $script:PastaScript $f) -Destination (Join-Path $prot $f) -Force }
    }
    # Configurações do pendrive só entram em PC que ainda não tem as suas
    $cl = Join-Path $script:PastaScript 'config.local.json'; $cd = Join-Path $prot 'config.local.json'
    if ($script:PastaScript -ine $prot -and [IO.File]::Exists($cl) -and -not [IO.File]::Exists($cd)) { Copy-Item -LiteralPath $cl -Destination $cd }
    foreach ($s in 'estado', 'quarentena') { [void][IO.Directory]::CreateDirectory((Join-Path $prot $s)) }
    [IO.File]::WriteAllText((Join-Path $prot 'instalacao.json'), (@{ destino = $dest } | ConvertTo-Json))
    Write-Host "  [ok] Cópia protegida em $prot"

    # 2) Pasta de uso: alunos leem e executam, só escrevem em logs\
    [void][IO.Directory]::CreateDirectory($dest)
    Invoke-Icacls @($dest, '/setowner', '*S-1-5-32-544', '/Q')
    Invoke-Icacls @($dest, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', '*S-1-5-32-545:(OI)(CI)RX', '/Q')
    $md = Join-Path $dest 'modulos'
    if ([IO.Directory]::Exists($md)) { Invoke-Icacls @($md, '/setowner', '*S-1-5-32-544', '/Q'); Invoke-Icacls @($md, '/reset', '/Q') }
    [void][IO.Directory]::CreateDirectory($md)
    $ma = Join-Path $dest 'ajuda'
    if ([IO.Directory]::Exists($ma)) { Invoke-Icacls @($ma, '/setowner', '*S-1-5-32-544', '/Q'); Invoke-Icacls @($ma, '/reset', '/Q') }
    [void][IO.Directory]::CreateDirectory($ma)
    foreach ($f in $script:ArquivosUso) {
        $a = Join-Path $dest $f
        if ([IO.File]::Exists($a)) { [IO.File]::SetAttributes($a, 'Normal'); [IO.File]::Delete($a) }
        Copy-Item -LiteralPath (Join-Path $script:PastaScript $f) -Destination $a
    }
    $logs = Join-Path $dest 'logs'
    [void][IO.Directory]::CreateDirectory($logs)
    Invoke-Icacls @($logs, '/grant', '*S-1-5-32-545:(OI)(CI)M', '/Q')
    Write-Host "  [ok] Programa em $dest"

    # 3) Pasta de pedidos e tarefa agendada
    Initialize-PastaPedido
    Write-Host "  [ok] Pasta de pedidos em $(Split-Path $script:Pastas.Pedido)"
    $s = New-Object -ComObject Schedule.Service
    $s.Connect()
    $raiz = $s.GetFolder('\')
    try { $raiz.DeleteTask($script:TarefaAntiga, 0) } catch { }      # da versão 1.0
    [void]$raiz.RegisterTask($script:TarefaReal, (Get-XmlTarefa '/sistema'), 6, $null, $null, 5, $script:SddlTarefa)
    Write-Host "  [ok] Tarefa agendada: $($script:TarefaReal)"
    [void]$raiz.RegisterTask($script:TarefaAtualizar, (Get-XmlTarefa '/atualizar-sistema' $true), 6, $null, $null, 5, $script:SddlAtualizar)
    Write-Host "  [ok] Atualização diária: $($script:TarefaAtualizar)"
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')      # agora com as configurações deste PC
    # 4) Atalho no Menu Iniciar com tecla de atalho (só ABRE a interface)
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($script:LnkMenu)
    $l.TargetPath = Join-Path $script:Pastas.Windows 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $l.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $prot 'ArrumaPC.ps1')`""
    $l.WorkingDirectory = $prot
    $l.WindowStyle = 7
    $l.IconLocation = "$(Join-Path $script:Pastas.Windows 'System32\cleanmgr.exe'),0"
    $l.Description = 'Abre o Arruma PC'
    try { $l.Hotkey = $cfg.TeclaDeAtalho } catch { Write-Host "  [!] Tecla de atalho inválida no config: $($cfg.TeclaDeAtalho)" }
    $l.Save()
    Write-Host "  [ok] Menu Iniciar: Arruma PC ($($cfg.TeclaDeAtalho))"
    Write-Host "`n  Pronto! Se a tecla de atalho não responder já, saia da conta e entre de novo.`n"
}

function Uninstall-ArrumaPC {
    if (-not (Test-Admin)) { throw 'Precisa ser administrador.' }
    Initialize-Nativo; Initialize-Pastas
    $prot = $script:Pastas.Protegida
    $dest = 'C:\Users\Public\ArrumaPC'
    try { $dest = ([IO.File]::ReadAllText((Join-Path $prot 'instalacao.json')) | ConvertFrom-Json).destino } catch { }
    $dest = Get-DestinoInstalacao $dest

    Write-Host "`n  Removendo o ArrumaPC…`n"
    $s = New-Object -ComObject Schedule.Service
    $s.Connect()
    Clear-WallpaperFixo
    foreach ($t in $script:TarefaReal, $script:TarefaAntiga, $script:TarefaAtualizar) {
        try { $s.GetFolder('\').DeleteTask($t, 0); Write-Host "  [ok] Tarefa removida: $t" } catch { Write-Host "  [-] Tarefa não existia: $t" }
    }
    if ([IO.File]::Exists($script:LnkMenu)) { [IO.File]::Delete($script:LnkMenu); Write-Host '  [ok] Atalho do Menu Iniciar removido' }

    $pp = Split-Path $script:Pastas.Pedido
    $e = [ArrumaPC.Nativo]::Ver($pp)
    if ($e -and $e.EhPasta -and -not $e.EhLink) {
        try { if ([IO.File]::Exists($script:Pastas.Pedido)) { [IO.File]::Delete($script:Pastas.Pedido) }; [IO.Directory]::Delete($pp, $false); Write-Host "  [ok] Pasta removida: $pp" } catch { Write-Host "  [-] Pasta mantida: $pp" }
    }

    # Só apaga os arquivos que o instalador criou (lista fixa), nunca a pasta inteira às cegas
    foreach ($p in @($dest, $prot)) {
        if (-not [IO.Directory]::Exists($p)) { continue }
        foreach ($f in ($script:ArquivosTodos + 'instalacao.json' + 'config.local.json')) {
            $a = Join-Path $p $f
            if ([IO.File]::Exists($a)) { try { [IO.File]::Delete($a) } catch { Write-Host "  [!] Não consegui apagar $a" } }
        }
        foreach ($sub in 'logs', 'estado', 'modulos', 'ajuda', 'backup', 'wallpapers') {
            $e = [ArrumaPC.Nativo]::Ver((Join-Path $p $sub))
            if ($e -and -not $e.EhLink) { [void][ArrumaPC.Nativo]::Apagar($e, $p, [DateTime]::MaxValue, (New-Object ArrumaPC.Limpeza), $false) }
        }
        $q = Join-Path $p 'quarentena'
        if ([IO.Directory]::Exists($q)) { try { [IO.Directory]::Delete($q, $false) } catch { Write-Host "  [!] A quarentena tem arquivos e foi mantida: $q" } }
        try { [IO.Directory]::Delete($p, $false); Write-Host "  [ok] Pasta removida: $p" } catch { Write-Host "  [-] Pasta mantida (ainda tem algo dentro): $p" }
    }
    Write-Host "`n  Pronto.`n"
}

