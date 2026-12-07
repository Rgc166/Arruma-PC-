# =====================================================================
#  LIMPEZA INTENSA: navegadores e projetos no disco
# =====================================================================

# ---------- 1. Navegadores (só do usuário atual; caminhos FIXOS no código) ----------
function Get-DefNavegadores {
    $l = $script:Pastas.Local; $r = $script:Pastas.Roaming
    return [ordered]@{
        chrome  = @{ Nome = 'Google Chrome'; Processos = @('chrome'); Alvos = @(, @("$l\Google\Chrome", 'User Data')) }
        edge    = @{ Nome = 'Microsoft Edge'; Processos = @('msedge'); Alvos = @(, @("$l\Microsoft\Edge", 'User Data')) }
        firefox = @{ Nome = 'Firefox'; Processos = @('firefox'); Alvos = @(@("$r\Mozilla\Firefox", 'Profiles'), @("$r\Mozilla\Firefox", 'profiles.ini'), @("$r\Mozilla\Firefox", 'installs.ini'), @("$l\Mozilla\Firefox", 'Profiles')) }
        brave   = @{ Nome = 'Brave'; Processos = @('brave'); Alvos = @(, @("$l\BraveSoftware\Brave-Browser", 'User Data')) }
        opera   = @{ Nome = 'Opera'; Processos = @('opera'); Alvos = @(@("$r\Opera Software", 'Opera Stable'), @("$r\Opera Software", 'Opera GX Stable'), @("$l\Opera Software", 'Opera Stable'), @("$l\Opera Software", 'Opera GX Stable')) }
    }
}

function Get-AlvosNavegador($Def) {
    # Alvos que existem, já conferidos: @{ Base = caminho real; Entrada }
    $x = New-Object Collections.ArrayList
    foreach ($a in $Def.Alvos) {
        $v = [ArrumaPC.Nativo]::Ver($a[0])
        if ($null -eq $v -or -not $v.EhPasta -or $v.EhLink) { continue }
        $base = [ArrumaPC.Nativo]::CaminhoReal($a[0])
        $ok = $false
        foreach ($p in $script:Pastas.Local, $script:Pastas.Roaming) { $pr = [ArrumaPC.Nativo]::CaminhoReal($p); if ($base -and $pr -and [ArrumaPC.Nativo]::Dentro($base, $pr)) { $ok = $true } }
        if (-not $ok) { continue }
        $e = [ArrumaPC.Nativo]::Ver("$base\$($a[1])")
        if ($null -ne $e -and -not $e.EhLink) { [void]$x.Add(@{ Base = $base; Entrada = $e }) }
    }
    return , $x
}

function Get-Navegadores($Cfg) {
    # Situação de cada navegador: existe? quantos perfis? quanto ocupa? está aberto?
    $sess = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $l = New-Object Collections.ArrayList
    $defs = Get-DefNavegadores
    foreach ($id in $defs.Keys) {
        $d = $defs[$id]
        $alvos = Get-AlvosNavegador $d
        $bytes = [long]0; $perfis = 0
        foreach ($a in $alvos) {
            if ($a.Entrada.EhPasta) { $bytes += [ArrumaPC.Nativo]::Medir($a.Entrada.Caminho, [DateTime]::MaxValue, $false).Bytes } else { $bytes += $a.Entrada.Tamanho }
            try {
                $ls = Join-Path $a.Entrada.Caminho 'Local State'
                if ([IO.File]::Exists($ls)) { $perfis += @(([IO.File]::ReadAllText($ls, [Text.Encoding]::UTF8) | ConvertFrom-Json).profile.info_cache.PSObject.Properties).Count }
                elseif ($id -eq 'firefox' -and $a.Entrada.Nome -eq 'Profiles' -and [ArrumaPC.Nativo]::Dentro($a.Entrada.Caminho, [ArrumaPC.Nativo]::CaminhoReal($script:Pastas.Roaming))) { $perfis += @([ArrumaPC.Nativo]::Listar($a.Entrada.Caminho) | Where-Object { $_.EhPasta }).Count }
            } catch { }
        }
        $ab = @(Get-Process -Name $d.Processos -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess }).Count
        [void]$l.Add([pscustomobject]@{ Id = $id; Nome = $d.Nome; Existe = ($alvos.Count -gt 0); Permitido = ($id -in $Cfg.Navegadores); Bytes = $bytes; Perfis = $perfis; Abertos = $ab
                Caminhos = @($alvos | ForEach-Object { $_.Entrada.Caminho }) })
    }
    return , $l
}

# Processos que nunca são fechados pelo ArrumaPC
$script:ProcessosIntocaveis = @('system', 'idle', 'registry', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'svchost', 'dwm', 'fontdrvhost', 'explorer',
    'sihost', 'taskhostw', 'ctfmon', 'msmpeng', 'searchindexer', 'searchhost', 'searchprotocolhost', 'searchfilterhost', 'runtimebroker', 'spoolsv', 'audiodg', 'conhost', 'lsaiso', 'securityhealthservice', 'memory compression')

function Test-ProcessoIntocavel($P) {
    $n = $P.ProcessName.ToLowerInvariant()
    return ($P.Id -le 4 -or $P.Id -eq $PID -or $n -in $script:ProcessosIntocaveis -or $n -like 'veyon*' -or $n -like 'lanschool*' -or $n -like 'lskl*')
}

function Stop-Programas([int[]]$Pids) {
    # Fecha com educação, espera e só então força. Devolve quantos continuaram abertos.
    $vivos = @()
    foreach ($i in $Pids) {
        $p = Get-Process -Id $i -ErrorAction SilentlyContinue
        if ($null -eq $p -or (Test-ProcessoIntocavel $p)) { continue }
        $vivos += $p
        try { if ($p.MainWindowHandle -ne [IntPtr]::Zero) { [void]$p.CloseMainWindow() } } catch { }
    }
    $ate = (Get-Date).AddSeconds(6)
    while ((Get-Date) -lt $ate -and @($vivos | Where-Object { -not $_.HasExited }).Count) { Start-Sleep -Milliseconds 300 }
    foreach ($p in $vivos) {
        try { if (-not $p.HasExited) { Write-Registro "Forçando o fechamento: $($p.ProcessName) ($($p.Id))"; $p.Kill(); [void]$p.WaitForExit(4000) } } catch { }
    }
    return @($vivos | Where-Object { try { -not $_.HasExited } catch { $false } }).Count
}

function Clear-Navegadores([string[]]$Ids, $Cfg) {
    # Apaga de vez os perfis do usuário ATUAL. Políticas do sistema (HKLM) não são tocadas.
    $sess = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $defs = Get-DefNavegadores
    $res = New-Object Collections.ArrayList
    $n = 0
    foreach ($id in $Ids) {
        if (Test-Cancelado) { break }
        $n++
        if ($id -notin $Cfg.Navegadores -or $id -notin $defs.Keys) { Write-Registro "Navegador não permitido no config: $id"; continue }
        $d = $defs[$id]
        Send-Progresso "Limpando $($d.Nome)…" ([int](100 * ($n - 1) / $Ids.Count))
        # O Edge pode reabrir sozinho em segundo plano: tenta algumas vezes
        for ($t = 1; $t -le 3; $t++) {
            $ps = @(Get-Process -Name $d.Processos -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sess } | ForEach-Object { $_.Id })
            if (-not $ps.Count) { break }
            [void](Stop-Programas ([int[]]$ps))
            Start-Sleep -Milliseconds 500
        }
        $r = New-Object ArrumaPC.Limpeza
        $tudo = $true
        $alvos = Get-AlvosNavegador $d
        foreach ($a in $alvos) { if (-not [ArrumaPC.Nativo]::Apagar($a.Entrada, $a.Base, [DateTime]::MaxValue, $r, $false, $true)) { $tudo = $false } }
        $txt = if (-not $alvos.Count) { 'não tinha dados' } elseif ($tudo) { "limpo ($(Format-Tamanho $r.Bytes))" } else { "limpo em parte: $($r.Pulados) arquivos em uso ($(Format-Tamanho $r.Bytes))" }
        Write-Registro "$($d.Nome): $txt"
        [void]$res.Add([pscustomobject]@{ Nome = $d.Nome; Ok = $tudo; Bytes = $r.Bytes; Texto = $txt })
    }
    return , $res
}

# ---------- 2. Projetos no disco (processo de ADMINISTRADOR, confirmado por UAC) ----------
function Get-NaoUnidade {
    # Pastas que nunca podem ser tratadas como "um projeto" (perfis e pastas conhecidas de TODOS os usuários)
    $l = New-Object Collections.Generic.List[string]
    foreach ($p in $script:Protegidas) { $l.Add($p) }
    $perfis = @()
    try { $perfis = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\*' -ErrorAction SilentlyContinue | ForEach-Object { $_.ProfileImagePath }) } catch { }
    $users = Split-Path $env:PUBLIC
    try { $perfis += @([ArrumaPC.Nativo]::Listar($users) | Where-Object { $_.EhPasta } | ForEach-Object { $_.Caminho }) } catch { }
    $l.Add($users)
    foreach ($p in $perfis) {
        if (-not $p) { continue }
        $p = [Environment]::ExpandEnvironmentVariables($p).TrimEnd('\')
        $l.Add($p)
        foreach ($s in 'Desktop', 'Documents', 'Downloads', 'Pictures', 'Videos', 'Music', 'OneDrive', 'OneDrive\Desktop', 'OneDrive\Documents', 'source', 'source\repos', 'AndroidStudioProjects', 'Unity Projects', 'UnityProjects') { $l.Add("$p\$s") }
    }
    return , ([string[]]$l)
}

function Get-DonoProjeto([string]$Caminho) {
    if ($Caminho -match '^[A-Za-z]:\\Users\\([^\\]+)') { return $Matches[1] }
    # Traduzir o identificador em nome é lento (contas de outros PCs): guarda cada resposta
    try {
        $sid = [IO.File]::GetAccessControl($Caminho).GetOwner([Security.Principal.SecurityIdentifier])
        if ($null -eq $script:Donos) { $script:Donos = @{} }
        if (-not $script:Donos.ContainsKey($sid.Value)) { $script:Donos[$sid.Value] = $(try { ($sid.Translate([Security.Principal.NTAccount]).Value -split '\\')[-1] } catch { 'outro PC' }) }
        return $script:Donos[$sid.Value]
    } catch { return '?' }
}

function Find-ProjetosDisco($Cfg) {
    # 1) ACHA os projetos sem medir (rápido). Cada um entra na fila do Buscador e aparece na janela na hora.
    # 2) Depois MEDE um por um em segundo plano (tamanho e último uso). Só projeto medido pode ser apagado.
    [ArrumaPC.Buscador]::Zerar()
    [ArrumaPC.Buscador]::Transmitir = $true
    $nao = Get-NaoUnidade
    $l = New-Object 'Collections.Generic.List[ArrumaPC.Projeto]'
    try {
        $raizes = if ($script:RaizesTeste) { $script:RaizesTeste } else { @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.Name }) }
        foreach ($r in $raizes) {
            if ([ArrumaPC.Buscador]::Cancelar) { break }
            Write-Registro "Procurando projetos em $r"
            foreach ($p in [ArrumaPC.Buscador]::Procurar($r, $Cfg.Regras, $Cfg.RxDiscoNomes, $Cfg.RxDiscoCaminhos, $nao, [DateTime]::MaxValue, $false, $false)) { $l.Add($p) }
        }
        Write-Registro "Projetos encontrados: $($l.Count). Medindo…"
        foreach ($p in $l) {
            if ([ArrumaPC.Buscador]::Cancelar) { break }
            if ($p.Dono -eq '…') { $p.Dono = Get-DonoProjeto $p.Caminho }
            [ArrumaPC.Buscador]::Medir($p)
        }
    } finally { [ArrumaPC.Buscador]::Transmitir = $false }
    Write-Registro "Projetos encontrados: $($l.Count)$(if ([ArrumaPC.Buscador]::Cancelar) { ' (busca cancelada antes do fim)' })"
    return , $l
}

function Test-ProjetoApagavel($P, $Cfg, $NaoUnidade) {
    # Última conferência, imediatamente antes de apagar. Devolve '' ou o motivo da recusa.
    $c = $P.Caminho
    if ($c -notmatch '^[A-Za-z]:\\.') { return 'caminho não permitido' }
    $e = [ArrumaPC.Nativo]::Ver($c)
    if ($null -eq $e) { return 'não existe mais' }
    if ($e.EhLink -or $e.EhPasta -ne $P.EhPasta) { return 'mudou desde a busca' }
    if (-not [ArrumaPC.Nativo]::Confere($c, [IO.Path]::GetDirectoryName($c))) { return 'não passou na conferência de segurança' }
    if ([ArrumaPC.Buscador]::Proibido($c, $Cfg.RxDiscoNomes, $Cfg.RxDiscoCaminhos)) { return 'está numa pasta proibida' }
    foreach ($n in $NaoUnidade) { if ($n -ieq $c -or [ArrumaPC.Nativo]::Dentro($n, $c)) { return 'contém uma pasta protegida' } }
    if ($e.EhPasta) {
        try { $l = [ArrumaPC.Nativo]::Listar($c) } catch { return 'sem acesso' }
        $t = [ArrumaPC.Nativo]::Detectar($l, $Cfg.Regras)
        if ([ArrumaPC.Buscador]::PareceInstalacao($l)) { return 'parece um programa instalado' }
    } else { $t = [ArrumaPC.Nativo]::DetectarArquivo($e.Nome, $Cfg.Regras) }
    if ($null -eq $t -or -not $t.Apagavel) { return 'não é mais detectado como projeto' }
    return ''
}

function Get-ProcessosProjetos($Projetos, $Cfg) {
    # Quem precisa ser fechado: processos conhecidos de cada tipo + quem tem arquivos abertos (Restart Manager)
    $achados = @{}
    $tipos = @($Projetos | ForEach-Object { $_.Tipo } | Select-Object -Unique)
    $todos = @(Get-Process)
    foreach ($r in $Cfg.Regras) {
        if ($r.Nome -notin $tipos) { continue }
        foreach ($n in $r.Processos) {
            $nome, $filtro = $n -split ':', 2
            if ($nome -match '^[*?]*$') { continue }
            foreach ($p in $todos) {
                if ($p.ProcessName -notlike $nome -or (Test-ProcessoIntocavel $p)) { continue }
                if ($filtro) {
                    $cl = (Get-CimInstance Win32_Process -Filter "ProcessId=$($p.Id)" -ErrorAction SilentlyContinue).CommandLine
                    if (-not $cl -or $cl.IndexOf($filtro, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
                }
                if (-not $achados.ContainsKey($p.Id)) { $achados[$p.Id] = @{ P = $p; Motivo = "programa de $($r.Nome)" } }
            }
        }
    }
    $arqs = New-Object Collections.Generic.List[string]
    foreach ($p in $Projetos) {
        if ($arqs.Count -ge 20000) { break }
        if ($p.EhPasta) { $arqs.AddRange([ArrumaPC.Nativo]::Arquivos($p.Caminho, 3000)) } else { $arqs.Add($p.Caminho) }
    }
    $fixos = @()
    foreach ($i in [ArrumaPC.Reinicio]::Processos($arqs.ToArray())) {
        $p = Get-Process -Id $i -ErrorAction SilentlyContinue
        if ($null -eq $p) { continue }
        if (Test-ProcessoIntocavel $p) { if ($p.Id -ne $PID) { $fixos += $p.ProcessName }; continue }
        if (-not $achados.ContainsKey($p.Id)) { $achados[$p.Id] = @{ P = $p; Motivo = 'está com arquivos abertos' } }
    }
    $l = @($achados.Values | ForEach-Object { [pscustomobject]@{ Pid = $_.P.Id; Nome = $_.P.ProcessName; Titulo = $_.P.MainWindowTitle; Motivo = $_.Motivo } } | Sort-Object Nome)
    return @{ Fechar = $l; Intocaveis = @($fixos | Select-Object -Unique) }
}

function Remove-ProjetosDisco($Projetos, [int[]]$Pids, $Cfg) {
    # Exclusão TOTAL e definitiva (sem Lixeira). Só roda no processo de administrador.
    if (-not (Test-Admin) -and -not $script:RaizesTeste) { throw 'Apagar projetos precisa de administrador.' }
    $nao = Get-NaoUnidade
    if ($Pids.Count) { Send-Progresso 'Fechando programas…' 0; [void](Stop-Programas $Pids) }
    $res = New-Object Collections.ArrayList
    $n = 0
    foreach ($p in $Projetos) {
        if (Test-Cancelado) { Write-Registro 'Cancelado: os próximos projetos não foram apagados.'; break }
        Send-Progresso "($($n + 1) de $($Projetos.Count)) Apagando $($p.Nome)…" ([int](100 * $n / $Projetos.Count))
        $n++
        $bytes = [long]0
        $motivo = Test-ProjetoApagavel $p $Cfg $nao
        if (-not $motivo) {
            $pai = [IO.Path]::GetDirectoryName($p.Caminho)
            $r = New-Object ArrumaPC.Limpeza
            $ok = [ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($p.Caminho), $pai, [DateTime]::MaxValue, $r, $false, $true)
            foreach ($x in @($p.Extras)) { if ($x -and [IO.Path]::GetDirectoryName($x) -ieq $pai) { [void][ArrumaPC.Nativo]::Apagar([ArrumaPC.Nativo]::Ver($x), $pai, [DateTime]::MaxValue, $r, $false) } }
            $bytes = $r.Bytes
            if (-not $ok) { $motivo = "$($r.Pulados) arquivo(s) em uso ou sem permissão; o resto foi apagado" }
        }
        Write-Registro "$(if ($motivo) { '✖' } else { '✔' }) $($p.Caminho)$(if ($motivo) { ": $motivo" }) [$(Format-Tamanho $bytes)]"
        [void]$res.Add([pscustomobject]@{ Caminho = $p.Caminho; Nome = $p.Nome; Ok = (-not $motivo); Bytes = $bytes; Texto = $(if ($motivo) { $motivo } else { 'apagado' }) })
    }
    $b = [long]0; foreach ($x in $res) { $b += $x.Bytes }
    Write-Registro "RESUMO: $(@($res | Where-Object { $_.Ok }).Count) de $($Projetos.Count) projetos apagados, $(Format-Tamanho $b) liberados"
    return , $res
}

function Open-JanelaProjetos {
    # Abre a janela "Projetos no disco" como administrador e espera ela fechar
    $sc = Get-ScriptElevado
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $pi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$sc`" /projetos-admin"
    $pi.UseShellExecute = $true; $pi.WindowStyle = 'Hidden'
    if (-not (Test-Admin)) { $pi.Verb = 'runas' }
    try { $p = [Diagnostics.Process]::Start($pi) } catch { throw 'O pedido de administrador foi recusado. Nada foi aberto.' }
    while ($p -and -not $p.HasExited) { Start-Sleep -Milliseconds 500; if (Test-Cancelado) { return } }
}

function Show-JanelaProjetos {
    Initialize-Nativo; Initialize-Pastas
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $col = { param($t, $campo, $larg, $tpl) "<GridViewColumn Width=`"$larg`"><GridViewColumn.Header><GridViewColumnHeader Content=`"$t`" Tag=`"$campo`"/></GridViewColumn.Header><GridViewColumn.CellTemplate><DataTemplate>$tpl</DataTemplate></GridViewColumn.CellTemplate></GridViewColumn>" }
    $txt = { param($campo, $cor, $extra) "<TextBlock Text=`"{Binding $campo}`" Foreground=`"$cor`" FontSize=`"12.5`" TextTrimming=`"CharacterEllipsis`" VerticalAlignment=`"Center`" $extra/>" }
    $abrir = '<Button Uid="abrir" Tag="{Binding Caminho}" Content="📂" ToolTip="Abrir no Explorer" Cursor="Hand" Width="30" Height="24" FontFamily="Segoe UI Emoji" FontSize="13" Foreground="White"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="6" Background="Transparent"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>'
    # Larguras somam menos que a janela: sem barra de rolagem horizontal (e sem o quadradinho claro no canto)
    $colunas = (& $col '' 'Marcado' 34 '<CheckBox Style="{StaticResource MarcaLista}" IsChecked="{Binding Marcado, Mode=TwoWay}" VerticalAlignment="Center"/>') +
        (& $col 'Nome' 'Nome' 180 (& $txt 'Nome' 'White' 'FontWeight="SemiBold"')) +
        (& $col 'Tipo' 'Tipo' 120 '<StackPanel Orientation="Horizontal"><Ellipse Width="10" Height="10" Fill="{Binding Cor}" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="{Binding Tipo}" Foreground="White" FontSize="12.5"/></StackPanel>') +
        (& $col 'Caminho' 'Caminho' 280 (& $txt 'Caminho' '#B4C3E2' 'ToolTip="{Binding Caminho}"')) +
        (& $col 'Tamanho' 'Bytes' 92 (& $txt 'TamanhoTexto' 'White' 'HorizontalAlignment="Right"')) +
        (& $col 'Último uso' 'UltimoUso' 88 (& $txt 'UsoTexto' '#B4C3E2' '')) +
        (& $col 'Usuário' 'Dono' 96 (& $txt 'Dono' '#B4C3E2' '')) +
        (& $col 'Resultado' 'Estado' 96 (& $txt 'Estado' '#FF9DAE' 'ToolTip="{Binding Estado}"')) +
        (& $col '' '' 44 $abrir)
    $xaml = @"
<Window $($script:XmlNs) Title="Projetos no disco" Width="1100" Height="680" MaxWidth="{x:Static SystemParameters.PrimaryScreenWidth}" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS-->
    <SolidColorBrush x:Key="{x:Static SystemColors.ControlBrushKey}" Color="#0A1530"/>
    <Style TargetType="GridViewColumnHeader"><Setter Property="Foreground" Value="#B4C3E2"/><Setter Property="FontSize" Value="12"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="GridViewColumnHeader"><Border Background="Transparent" Padding="6,6"><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter></Style>
    <Style TargetType="ListViewItem"><Setter Property="Focusable" Value="False"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListViewItem">
      <Border x:Name="b" Background="{StaticResource Cartao}" CornerRadius="8" Margin="0,0,0,3" Padding="0,5"><GridViewRowPresenter VerticalAlignment="Center"/></Border>
      <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#1D3163"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="Pilula" TargetType="RadioButton"><Setter Property="Foreground" Value="White"/><Setter Property="FontSize" Value="12"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,6,6"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton"><Border x:Name="b" CornerRadius="12" BorderThickness="1" BorderBrush="{StaticResource Borda}" Background="{StaticResource Cartao}" Padding="11,4"><ContentPresenter/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="b" Property="Background" Value="White"/><Setter Property="Foreground" Value="#0A1530"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  </Window.Resources>
  <Border Background="{StaticResource Fundo}" CornerRadius="18" BorderBrush="#7A3145" BorderThickness="1"><Grid>
   <Grid Margin="22,0,22,18">
    <Grid.RowDefinitions><RowDefinition Height="70"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid x:Name="cabecalho" Background="Transparent"><StackPanel VerticalAlignment="Center"><TextBlock Text="Projetos no disco" FontSize="22" FontWeight="Bold" Foreground="White"/>
      <TextBlock x:Name="sub" Text="Apagar aqui é definitivo: não vai para a Lixeira." FontSize="12.5" Foreground="#FF9DAE"/></StackPanel>
      <Button x:Name="fechar" Style="{StaticResource BotaoX}" ToolTip="Fechar"/></Grid>
    <Grid Grid.Row="1" Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <Border Background="#060E22" CornerRadius="10" BorderBrush="{StaticResource Borda}" BorderThickness="1" Height="36"><Grid><TextBlock x:Name="buscaDica" Text="Procurar por nome, caminho ou usuário…" Foreground="#8296C2" FontSize="13" VerticalAlignment="Center" Margin="13,0" IsHitTestVisible="False"/>
        <TextBox x:Name="busca" Background="Transparent" BorderThickness="0" Foreground="White" CaretBrush="White" FontSize="13" VerticalContentAlignment="Center" Padding="8,0"/></Grid></Border>
      <Button x:Name="marcarVisiveis" Grid.Column="1" Height="36" Margin="8,0,0,0" FontSize="12" Style="{StaticResource BotaoFraco}" Content="Selecionar todos da lista"/>
      <Button x:Name="limparSel" Grid.Column="2" Height="36" Margin="8,0,0,0" FontSize="12" Style="{StaticResource BotaoFraco}" Content="Limpar seleção"/>
      <Button x:Name="buscar" Grid.Column="3" Height="36" Margin="8,0,0,0" FontSize="12" Style="{StaticResource BotaoFraco}" Content="Buscar de novo"/></Grid>
    <WrapPanel x:Name="pilulas" Grid.Row="2"/>
    <ListView x:Name="lista" Grid.Row="3" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.ScrollUnit="Pixel"><ListView.View><GridView AllowsColumnReorder="False">$colunas</GridView></ListView.View></ListView>
    <StackPanel Grid.Row="4" Margin="0,8,0,0"><TextBlock x:Name="etapa" Foreground="{StaticResource Suave}" FontSize="12.5" TextTrimming="CharacterEllipsis" Margin="0,0,0,6" Text=" "/><ProgressBar x:Name="barra"/></StackPanel>
    <Grid Grid.Row="5" Margin="0,12,0,0"><TextBlock x:Name="rodape" Foreground="White" FontSize="14" FontWeight="SemiBold" VerticalAlignment="Center"/>
      <Button x:Name="apagar" Style="{StaticResource BotaoPerigo}" HorizontalAlignment="Right" MinWidth="230" Content="Apagar selecionados" IsEnabled="False"/></Grid>
   </Grid>
   $($script:XamlSobre)
  </Grid></Border>
</Window>
"@
    $w = New-Janela $xaml
    $u = @{ W = $w; Cfg = $cfg; Trab = $null; Projs = @(); Tipo = ''; Ordem = 'Bytes'; Desc = $true; Procs = $null; Confirmando = ''; AoFechar = $null
            Visiveis = (New-Object 'Collections.ObjectModel.ObservableCollection[ArrumaPC.Projeto]'); UltimaPilula = [DateTime]::MinValue }
    foreach ($n in @('cabecalho', 'fechar', 'sub', 'busca', 'buscaDica', 'marcarVisiveis', 'limparSel', 'buscar', 'pilulas', 'lista', 'etapa', 'barra', 'rodape', 'apagar') + $script:NomesSobre) { $u[$n] = $w.FindName($n) }
    $script:UI = $u
    $u.lista.ItemsSource = $u.Visiveis
    $u.Ocupado = { [bool]$script:UI.Trab }
    Initialize-Bandeja
    Initialize-Sobre
    $u.cabecalho.Add_MouseLeftButtonDown({ try { $script:UI.W.DragMove() } catch { } })
    $u.fechar.Add_Click({ Request-Fechar })
    $u.busca.Add_TextChanged({ $script:UI.buscaDica.Visibility = $(if ($script:UI.busca.Text) { 'Hidden' } else { 'Visible' }); Update-ListaProjetos })
    $u.marcarVisiveis.Add_Click({ foreach ($p in $script:UI.lista.ItemsSource) { $p.Marcado = $true }; Update-RodapeProjetos })
    $u.limparSel.Add_Click({ foreach ($p in $script:UI.Projs) { $p.Marcado = $false }; Update-RodapeProjetos })
    $u.buscar.Add_Click({ if ($script:UI.Trab) { [ArrumaPC.Buscador]::Cancelar = $true; $script:UI.Trab.Sinal.Cancelar = $true; $script:UI.etapa.Text = 'Cancelando…' } else { Start-BuscaDisco } })
    $u.lista.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] {
            param($s, $e)
            $u = $script:UI
            if ($e.OriginalSource -is [Windows.Controls.GridViewColumnHeader] -and $e.OriginalSource.Tag) {
                $t = [string]$e.OriginalSource.Tag
                if ($u.Ordem -eq $t) { $u.Desc = -not $u.Desc } else { $u.Ordem = $t; $u.Desc = $t -in 'Bytes', 'UltimoUso', 'Marcado' }
                Update-ListaProjetos
            } elseif ($e.OriginalSource -is [Windows.Controls.Button] -and $e.OriginalSource.Uid -eq 'abrir') {
                Open-PastaProjeto ([string]$e.OriginalSource.Tag)
            } else { Update-RodapeProjetos }
        })
    $u.apagar.Add_Click({
            $u = $script:UI
            if ($u.Trab) { return }
            # Só o que já foi medido: ninguém apaga sem ver o tamanho
            $u.Escolhidos = [ArrumaPC.Projeto[]]@($u.Projs | Where-Object { $_.Marcado -and $_.Medido })
            if (-not $u.Escolhidos.Count) { return }
            $u.etapa.Text = 'Vendo quais programas usam esses projetos…'; $u.barra.IsIndeterminate = $true
            $u.Trab = Start-Trabalho 'disco-processos' $u.Escolhidos $null
            Update-RodapeProjetos
        })
    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(150)
    $rel.Add_Tick({ try { Update-JanelaProjetos } catch { $script:UI.etapa.Text = $_.Exception.Message } })
    $rel.Start()
    Start-BuscaDisco
    Invoke-Janela $w
    $rel.Stop()
}

function Start-BuscaDisco {
    $u = $script:UI
    $u.Projs = @(); $u.Tipo = ''; Update-Pilulas; Update-ListaProjetos
    $u.barra.IsIndeterminate = $true; $u.etapa.Text = 'Procurando projetos…'
    $u.Trab = Start-Trabalho 'disco-buscar' $null $null
    Update-RodapeProjetos
}
function Test-BuscandoProjetos { return [bool]($script:UI.Trab -and $script:UI.Trab.Etapa -eq 'disco-buscar') }
function Update-RodapeProjetos {
    $u = $script:UI; $n = 0; $b = [long]0; $pend = 0
    foreach ($p in $u.Projs) { if ($p.Marcado) { if ($p.Medido) { $n++; $b += $p.Bytes } else { $pend++ } } }
    $u.rodape.Text = "Selecionados: $n de $($u.Projs.Count)  •  $(Format-Tamanho $b)$(if ($pend) { "  •  $pend sem tamanho ainda (não entram na exclusão)" })"
    $oc = [bool]$u.Trab
    # Durante a BUSCA a lista continua usável (rolar, pesquisar, marcar); só apagar espera terminar
    $trava = $oc -and -not (Test-BuscandoProjetos)
    $u.apagar.IsEnabled = (-not $oc -and $n -gt 0)
    $u.apagar.Content = $(if ($n) { "Apagar $n DEFINITIVAMENTE" } else { 'Apagar selecionados' })
    $u.lista.IsEnabled = -not $trava; $u.marcarVisiveis.IsEnabled = -not $trava; $u.limparSel.IsEnabled = -not $trava
    $u.buscar.Content = $(if ($oc) { 'Cancelar' } else { 'Buscar de novo' })
}
function Test-FiltroProjeto($P) {
    $u = $script:UI
    $f = $u.busca.Text.Trim()
    return ((-not $u.Tipo -or $P.Tipo -eq $u.Tipo) -and (-not $f -or "$($P.Nome) $($P.Caminho) $($P.Dono)".IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0))
}
function Update-ListaProjetos {
    # Remonta a lista visível (filtro e ordem). Durante a busca, mantém a ordem em que foram achados.
    $u = $script:UI
    $l = @($u.Projs | Where-Object { Test-FiltroProjeto $_ })
    if (-not (Test-BuscandoProjetos)) { $l = @($l | Sort-Object -Property $u.Ordem -Descending:$u.Desc) }
    $u.Visiveis.Clear()
    foreach ($p in $l) { $u.Visiveis.Add($p) }
}
function Add-ProjetosAoVivo {
    # Esvazia a fila do Buscador: os novos entram no fim da lista, sem mexer na rolagem
    $u = $script:UI
    $novos = @([ArrumaPC.Buscador]::Retirar(400))
    if (-not $novos.Count) { return }
    $u.Projs = @($u.Projs) + $novos
    foreach ($p in $novos) { if (Test-FiltroProjeto $p) { $u.Visiveis.Add($p) } }
    if (([DateTime]::Now - $u.UltimaPilula).TotalMilliseconds -gt 1500) { $u.UltimaPilula = [DateTime]::Now; Update-Pilulas }
    Update-RodapeProjetos
}
function Open-PastaProjeto([string]$Caminho) {
    # Abre o Explorer com o projeto selecionado. Caminho vem da própria lista (nunca de fora).
    if ($Caminho -notmatch '^[A-Za-z]:\\[^"]+$') { return }
    if ($null -eq [ArrumaPC.Nativo]::Ver($Caminho)) { Show-Aviso 'Não achei mais este projeto' '' "Ele pode ter sido apagado ou movido:`n$Caminho"; return }
    try { Start-Process -FilePath (Join-Path $script:Pastas.Windows 'explorer.exe') -ArgumentList "/select,`"$Caminho`"" }
    catch { Show-Aviso 'Não deu para abrir a pasta' '' "O Windows não deixou abrir:`n$Caminho`n`nSe for de outro usuário, pode faltar permissão." }
}
function Update-Pilulas {
    $u = $script:UI
    $u.pilulas.Children.Clear()
    $grupos = @(@{ Nome = ''; Texto = "Todos ($($u.Projs.Count))" }) + @($u.Projs | Group-Object Tipo | Sort-Object Count -Descending | ForEach-Object { @{ Nome = $_.Name; Texto = "$($_.Name) ($($_.Count))" } })
    foreach ($g in $grupos) {
        $r = New-Object Windows.Controls.RadioButton
        $r.Style = $u.W.FindResource('Pilula'); $r.Content = $g.Texto; $r.Tag = $g.Nome; $r.GroupName = 'tipos'
        $r.IsChecked = ($g.Nome -eq $u.Tipo)
        $r.Add_Checked({ param($s, $e) $script:UI.Tipo = [string]$s.Tag; Update-ListaProjetos })
        [void]$u.pilulas.Children.Add($r)
    }
}
function Update-JanelaProjetos {
    Update-Bandeja
    $u = $script:UI
    if (-not $u.Trab) { return }
    if ($u.Trab.Etapa -eq 'disco-buscar') {
        Add-ProjetosAoVivo
        if (-not [ArrumaPC.Buscador]::Cancelar) {
            $ac = [ArrumaPC.Buscador]::Encontrados; $md = [ArrumaPC.Buscador]::Medidos
            $u.etapa.Text = $(if ($md -gt 0) { "Medindo tamanhos: $md de $ac  •  já dá para pesquisar e marcar" } else { "Encontrados: $ac  •  $([ArrumaPC.Buscador]::PastaAtual)" })
            Set-TextoBandeja "Procurando projetos: $ac"
        }
    }
    Read-Trabalho $u.Trab {
        param($m)
        switch ($m.Tipo) {
            'etapa'     { if ($script:UI.Trab.Etapa -ne 'disco-buscar') { $script:UI.etapa.Text = $m.Texto; Set-TextoBandeja $m.Texto } }
            'progresso' { $script:UI.barra.IsIndeterminate = $false; $script:UI.barra.Maximum = $m.Maximo; $script:UI.barra.Value = $m.Valor }
        }
    }
    if (-not $u.Trab.Fim) { return }
    $f = $u.Trab.Fim
    Close-Trabalho $u.Trab; $u.Trab = $null
    $u.barra.IsIndeterminate = $false; $u.barra.Value = 0
    if (-not $f.Ok) { $u.etapa.Text = $f.Erro; Update-RodapeProjetos; Show-Aviso 'Não deu para continuar' '' $f.Erro; Complete-Bandeja 'Arruma PC' $f.Erro $false; return }
    switch ($f.Etapa) {
        'disco-buscar' {
            $u.Projs = @($f.Dados)
            Update-Pilulas; Update-ListaProjetos
            $u.etapa.Text = "$($u.Projs.Count) projetos encontrados$(if ([ArrumaPC.Buscador]::Cancelar) { ' (busca cancelada)' }). Nada foi alterado."
            Complete-Bandeja 'Busca terminada' "$($u.Projs.Count) projetos encontrados. Clique para ver." $true
        }
        'disco-processos' {
            $u.Procs = $f.Dados
            $b = [long]0; foreach ($p in $u.Escolhidos) { $b += $p.Bytes }
            $t = @()
            if (@($u.Procs.Fechar).Count) {
                $t += 'Estes programas serão fechados (trabalho não salvo será perdido):'
                $t += @($u.Procs.Fechar | Group-Object Nome | Select-Object -First 8 | ForEach-Object { "• $($_.Name)$(if ($_.Count -gt 1) { " ×$($_.Count)" }) — $($_.Group[0].Motivo)" })
            } else { $t += 'Nenhum programa precisa ser fechado.' }
            if (@($u.Procs.Intocaveis).Count) { $t += "O Windows também usa alguns arquivos ($($u.Procs.Intocaveis -join ', ')); o que estiver travado fica." }
            $t += ''; $t += @($u.Escolhidos | Select-Object -First 5 | ForEach-Object { "• $($_.Caminho)" })
            if ($u.Escolhidos.Count -gt 5) { $t += "…e mais $($u.Escolhidos.Count - 5)" }
            $u.etapa.Text = 'Esperando sua confirmação.'
            Show-Pergunta 'disco' "Você tem certeza? Vai apagar DEFINITIVAMENTE $($u.Escolhidos.Count) projeto(s) e fechar $(@($u.Procs.Fechar).Count) programa(s)." (Format-Tamanho $b) ($t -join "`n") 'Sim' 'perigo' {
                $u = $script:UI
                $u.barra.Value = 0
                $u.Trab = Start-Trabalho 'disco-apagar' @{ Projetos = $u.Escolhidos; Pids = [int[]]@($u.Procs.Fechar | ForEach-Object { $_.Pid }) } $null
                Update-RodapeProjetos
            }
            Complete-Bandeja 'Falta confirmar' 'Clique para confirmar a exclusão dos projetos.' $true
        }
        'disco-apagar' {
            $res = @($f.Dados); $b = [long]0
            $por = @{}; foreach ($x in $res) { $por[$x.Caminho] = $x; $b += $x.Bytes }
            $bons = @($res | Where-Object { $_.Ok })
            foreach ($p in $u.Projs) { if ($por.ContainsKey($p.Caminho)) { $p.Estado = $por[$p.Caminho].Texto; $p.Marcado = $false } }
            $u.Projs = @($u.Projs | Where-Object { -not ($por.ContainsKey($_.Caminho) -and $por[$_.Caminho].Ok) })
            Update-Pilulas; Update-ListaProjetos
            $ruins = @($res | Where-Object { -not $_.Ok })
            $t = @("Apagados: $($bons.Count)", "Falhas: $($ruins.Count)") + @($ruins | Select-Object -First 8 | ForEach-Object { "✖ $($_.Nome): $($_.Texto)" })
            $u.etapa.Text = "$($bons.Count) projetos apagados, $(Format-Tamanho $b) liberados."
            Show-Aviso 'Exclusão terminada' "$(Format-Tamanho $b) liberados" ($t -join "`n")
            Complete-Bandeja 'Exclusão terminada' "$($bons.Count) projetos apagados, $(Format-Tamanho $b) liberados." $false
        }
    }
    Update-RodapeProjetos
}
