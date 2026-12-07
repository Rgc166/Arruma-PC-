# =====================================================================
#  AJUSTES: config local do PC, wallpaper, nome do PC, eventos, tecla de atalho
# =====================================================================
# Segurança: nada daqui usa a tarefa do SYSTEM (qualquer aluno pode dispará-la). O que muda o PC
# inteiro roda num processo de ADMINISTRADOR (UAC), que valida tudo de novo e pede confirmação.
# O que a janela salva vai para config.local.json (um por PC): o Instalar.bat e as atualizações
# trocam o config.json, mas nunca esse arquivo.
$script:ChavesLocais = @('diasInatividade', 'diasProjetos', 'considerarUltimoAcesso', 'usarLixeira', 'diasRetencaoLogs', 'exclusoes',
    'tarefasAuto', 'teclaDeAtalho', 'github', 'atualizacaoAutomatica', 'areaDeTrabalho', 'wallpaper')
$script:ChavesArea = @('modo', 'atalhos', 'posicoes')
$script:ModosArea = @('padrao', 'simples', 'livre')
$script:EstilosWall = @('preencher', 'ajustar', 'centralizar')
$script:ChaveCSP = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
$script:RxAppId = '^[A-Za-z0-9._-]+![A-Za-z0-9._-]+$'

function Initialize-Ajustes {
    if ('ArrumaPC.TeclaGlobal' -as [type]) { return }
    Add-Type -Language CSharp -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Threading; using System.Text;
namespace ArrumaPC {
    public static class Papel {
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);
        public static bool Aplicar(string arq) { return SystemParametersInfo(0x14, 0, arq, 3); }
    }
    public static class TeclaGlobal {
        [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
        [DllImport("user32.dll", SetLastError = true)] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
        [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
        [DllImport("user32.dll")] static extern bool PeekMessage(out MSG m, IntPtr h, uint a, uint b, uint c);
        [DllImport("user32.dll")] static extern int ToUnicodeEx(uint vk, uint sc, byte[] st, StringBuilder s, int n, uint f, IntPtr hkl);
        [DllImport("user32.dll")] static extern IntPtr GetKeyboardLayout(uint t);
        [DllImport("user32.dll")] static extern uint MapVirtualKey(uint a, uint b);
        // 0 = livre; 1409 = ja registrada por outro; outro = erro
        public static int Testar(uint mods, uint vk) {
            if (!RegisterHotKey(IntPtr.Zero, 0xA77, mods, vk)) return Marshal.GetLastWin32Error();
            UnregisterHotKey(IntPtr.Zero, 0xA77); return 0;
        }
        // Ctrl+Alt = AltGr: no teclado brasileiro algumas combinacoes digitam um caractere
        public static string Digita(uint vk, bool shift) {
            byte[] st = new byte[256]; st[0x11] = 0x80; st[0x12] = 0x80; if (shift) st[0x10] = 0x80;
            StringBuilder s = new StringBuilder(8);
            int n = ToUnicodeEx(vk, MapVirtualKey(vk, 0), st, s, 8, 4, GetKeyboardLayout(0));
            return n > 0 && s[0] >= ' ' ? s.ToString(0, n) : "";
        }
        // Espera a combinacao numa thread propria (a janela so consulta o estado)
        public static volatile int Estado;   // 0 parado, 1 esperando, 2 apertada, 3 tempo esgotado, 4 nao registrou
        static volatile bool parar;
        public static void Parar() { parar = true; }
        public static void Esperar(uint mods, uint vk, int ms) {
            Estado = 1; parar = false;
            Thread t = new Thread(delegate() {
                if (!RegisterHotKey(IntPtr.Zero, 0xA78, mods | 0x4000, vk)) { Estado = 4; return; }
                try {
                    DateTime fim = DateTime.UtcNow.AddMilliseconds(ms); MSG m;
                    while (DateTime.UtcNow < fim && !parar) {
                        while (PeekMessage(out m, IntPtr.Zero, 0x312, 0x312, 1)) { Estado = 2; return; }
                        Thread.Sleep(30);
                    }
                    Estado = parar ? 0 : 3;
                } finally { UnregisterHotKey(IntPtr.Zero, 0xA78); }
            });
            t.IsBackground = true; t.Start();
        }
    }
}
'@
}

# ---------- config local ----------
function Test-Instalado { return [bool]($script:Pastas -and [IO.File]::Exists((Join-Path $script:Pastas.Protegida 'instalacao.json'))) }
function Get-ArquivoLocal {
    if (Test-Instalado) { return (Join-Path $script:Pastas.Protegida 'config.local.json') }
    return (Join-Path $script:PastaScript 'config.local.json')
}
function Read-ConfigLocal {
    $arq = Get-ArquivoLocal
    if (-not [IO.File]::Exists($arq)) { return $null }
    try { return ([IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json) }
    catch { throw "O config.local.json está com erro. Apague '$arq' para voltar ao padrão." }
}
function Join-ConfigLocal($Base, $Loc) {
    # Aplica por cima do config.json só as chaves conhecidas
    if ($null -eq $Loc) { return $Base }
    foreach ($p in $Loc.PSObject.Properties) {
        if ($p.Name -notin $script:ChavesLocais) { continue }
        if ($p.Name -in 'areaDeTrabalho', 'tarefasAuto') {
            $alvo = Get-Valor $Base $p.Name $null
            if ($null -eq $alvo) { $alvo = New-Object psobject; $Base | Add-Member -NotePropertyName $p.Name -NotePropertyValue $alvo -Force }
            foreach ($q in $p.Value.PSObject.Properties) { $alvo | Add-Member -NotePropertyName $q.Name -NotePropertyValue $q.Value -Force }
        } else { $Base | Add-Member -NotePropertyName $p.Name -NotePropertyValue $p.Value -Force }
    }
    return $Base
}

function Test-ConfigLocal($Loc) {
    # Valida tudo ANTES de gravar. Lança o motivo.
    if ($null -eq $Loc -or $Loc -isnot [psobject]) { throw 'Configuração vazia.' }
    foreach ($p in $Loc.PSObject.Properties) { if ($p.Name -notin $script:ChavesLocais) { throw "Opção desconhecida: $($p.Name)" } }
    $ex = @(Get-Valor $Loc 'exclusoes' @())
    if ($ex.Count -gt 300) { throw 'Exclusões demais (máximo 300).' }
    foreach ($e in $ex) { if ($e -isnot [string] -or $e.Length -gt 240 -or $e -match '["<>|]' -or $e.Trim() -in '', '*', '*.*') { throw "Exclusão inválida: '$e'" } }
    $t = Get-Valor $Loc 'tarefasAuto' $null
    if ($t) { foreach ($p in $t.PSObject.Properties) { if ($p.Name -notin $script:NomesTarefas.Keys -or $p.Value -isnot [bool]) { throw "Tarefa inválida: $($p.Name)" } } }
    $k = [string](Get-Valor $Loc 'teclaDeAtalho' '')
    if ($k) { [void](ConvertTo-Tecla $k) }
    $a = Get-Valor $Loc 'areaDeTrabalho' $null
    if ($a) {
        foreach ($p in $a.PSObject.Properties) { if ($p.Name -notin $script:ChavesArea) { throw "Opção desconhecida: areaDeTrabalho.$($p.Name)" } }
        if ((Get-Valor $a 'modo' 'padrao') -notin $script:ModosArea) { throw 'Modo da área de trabalho inválido.' }
        $vistos = @{}
        $lista = @(Get-Valor $a 'atalhos' @())
        if ($lista.Count -gt 60) { throw 'Atalhos demais (máximo 60).' }
        foreach ($x in $lista) {
            $n = [string](Get-Valor $x 'nome' '')
            if (-not $n.Trim() -or $n.Length -gt 80 -or $n.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { throw "Nome de atalho inválido: '$n'" }
            if ($vistos.ContainsKey($n.ToLowerInvariant())) { throw "Atalho repetido: '$n'" }
            $vistos[$n.ToLowerInvariant()] = 1
            $id = [string](Get-Valor $x 'appId' '')
            $cs = @(Get-Valor $x 'caminhos' @())
            if ($id) { if ($id -notmatch $script:RxAppId) { throw "App da Loja inválido: '$id'" } }
            elseif (-not $cs.Count) { throw "O atalho '$n' não tem programa." }
            foreach ($c in $cs) { if ($c -isnot [string] -or $c -notmatch '^(%[A-Za-z0-9()]+%|[A-Za-z]:)\\[^"<>|*?]+\.exe$') { throw "Programa inválido em '$n': $c" } }
        }
        foreach ($x in @(Get-Valor $a 'posicoes' @())) {
            foreach ($c in 'col', 'lin') { $v = 0; if (-not [int]::TryParse("$(Get-Valor $x $c '')", [ref]$v) -or $v -lt 0 -or $v -gt 300) { throw 'Posição de ícone inválida.' } }
        }
    }
    $w = Get-Valor $Loc 'wallpaper' $null
    if ($w) {
        if ((Get-Valor $w 'arquivo' '') -notmatch '^wallpaper-[0-9a-f]{12}\.jpg$') { throw 'Wallpaper inválido.' }
        if ((Get-Valor $w 'estilo' '') -notin $script:EstilosWall) { throw 'Estilo de wallpaper inválido.' }
        foreach ($b in 'fixar', 'bloqueio', 'reaplicar') { if ((Get-Valor $w $b $false) -isnot [bool]) { throw 'Opção de wallpaper inválida.' } }
    }
    # Faixas e o resto: a mesma conferência usada para rodar o app
    [void](Import-Config (Join-Path $script:PastaScript 'config.json') $Loc)
}

function Save-ConfigLocal($Loc) {
    Test-ConfigLocal $Loc
    $arq = Get-ArquivoLocal
    $txt = $Loc | ConvertTo-Json -Depth 8
    [IO.File]::WriteAllText("$arq.novo", $txt, (New-Object Text.UTF8Encoding($false)))
    if ([IO.File]::Exists($arq)) { [IO.File]::Replace("$arq.novo", $arq, [NullString]::Value) } else { [IO.File]::Move("$arq.novo", $arq) }
}

# ---------- wallpaper ----------
function Get-PastaWall { return (Join-Path $script:Pastas.Protegida 'wallpapers') }
function Convert-Wallpaper([string]$Origem, [string]$Pasta) {
    # Só entra imagem de verdade: decodifica e regrava como JPG. Devolve o nome do arquivo.
    Add-Type -AssemblyName PresentationCore, WindowsBase
    if ($Origem -notmatch '\.(jpe?g|png|bmp)$') { throw 'Escolha uma imagem .jpg, .png ou .bmp.' }
    if (-not [IO.File]::Exists($Origem)) { throw 'A imagem não existe mais.' }
    if ((New-Object IO.FileInfo $Origem).Length -gt 40MB) { throw 'A imagem é grande demais (máximo 40 MB).' }
    $bytes = [IO.File]::ReadAllBytes($Origem)
    $ms = New-Object IO.MemoryStream(, $bytes)
    try { $q = [Windows.Media.Imaging.BitmapDecoder]::Create($ms, 'PreservePixelFormat', 'OnLoad').Frames[0] } catch { throw 'O arquivo não é uma imagem válida.' }
    if ($q.PixelWidth -lt 200 -or $q.PixelHeight -lt 200 -or $q.PixelWidth -gt 16000 -or $q.PixelHeight -gt 16000) { throw 'Tamanho de imagem fora do aceitável.' }
    $e = New-Object Windows.Media.Imaging.JpegBitmapEncoder
    $e.QualityLevel = 95
    $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($q))
    $saida = New-Object IO.MemoryStream
    $e.Save($saida)
    $h = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($saida.ToArray())).Replace('-', '').Substring(0, 12).ToLowerInvariant()
    [void][IO.Directory]::CreateDirectory($Pasta)
    $nome = "wallpaper-$h.jpg"
    [IO.File]::WriteAllBytes((Join-Path $Pasta $nome), $saida.ToArray())
    return $nome
}
function Set-WallpaperUsuario([string]$Arquivo, [string]$Estilo) {
    Initialize-Ajustes
    if (-not [IO.File]::Exists($Arquivo)) { throw "Não achei o wallpaper: $Arquivo" }
    $v = @{ preencher = '10'; ajustar = '6'; centralizar = '0' }[$Estilo]
    if ($null -eq $v) { throw 'Estilo de wallpaper inválido.' }
    Set-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value $v
    Set-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'
    if (-not [ArrumaPC.Papel]::Aplicar($Arquivo)) { throw 'O Windows recusou o wallpaper (talvez esteja fixado para todos).' }
}
function Invoke-WallpaperAuto($Cfg) {
    # Chamado no fim do /auto
    $w = $Cfg.Wallpaper
    if (-not $w -or -not (Get-Valor $w 'reaplicar' $false)) { return }
    $arq = Join-Path (Get-PastaWall) ([string]$w.arquivo)
    try { Set-WallpaperUsuario $arq ([string]$w.estilo); Write-Registro 'Wallpaper reaplicado.' }
    catch { Add-Aviso "Wallpaper: $($_.Exception.Message)" }
}
function Set-WallpaperFixo([string]$Arquivo, [bool]$Bloqueio) {
    if (-not (Test-Path -LiteralPath $script:ChaveCSP)) { [void](New-Item -Path $script:ChaveCSP -Force) }
    $pares = @('DesktopImage'); if ($Bloqueio) { $pares += 'LockScreenImage' }
    foreach ($p in $pares) {
        [void](New-ItemProperty -LiteralPath $script:ChaveCSP -Name "${p}Path" -Value $Arquivo -PropertyType String -Force)
        [void](New-ItemProperty -LiteralPath $script:ChaveCSP -Name "${p}Url" -Value $Arquivo -PropertyType String -Force)
        [void](New-ItemProperty -LiteralPath $script:ChaveCSP -Name "${p}Status" -Value 1 -PropertyType DWord -Force)
    }
    if (-not $Bloqueio) { Clear-WallpaperFixo @('LockScreenImage') }
}
function Clear-WallpaperFixo([string[]]$Quais = @('DesktopImage', 'LockScreenImage')) {
    # Só solta o que aponta para a pasta do ArrumaPC
    if (-not (Test-Path -LiteralPath $script:ChaveCSP)) { return }
    $k = Get-ItemProperty -LiteralPath $script:ChaveCSP
    foreach ($p in $Quais) {
        if (([string](Get-Valor $k "${p}Path" '')).StartsWith((Get-PastaWall) + '\', [StringComparison]::OrdinalIgnoreCase)) {
            foreach ($s in 'Path', 'Url', 'Status') { Remove-ItemProperty -LiteralPath $script:ChaveCSP -Name "$p$s" -ErrorAction SilentlyContinue }
        }
    }
}

# ---------- nome do PC ----------
function Test-NomePC([string]$Nome) {
    # '' = serve; senão, o motivo
    if ($Nome.Length -lt 1 -or $Nome.Length -gt 15) { return 'Use de 1 a 15 caracteres.' }
    if ($Nome -cnotmatch '^[A-Za-z0-9-]+$') { return 'Só letras sem acento, números e hífen.' }
    if ($Nome -match '^-|-$') { return 'Não pode começar nem terminar com hífen.' }
    if ($Nome -match '^[0-9]+$') { return 'Não pode ter só números.' }
    if ($Nome -ieq $env:COMPUTERNAME) { return 'Este já é o nome do PC.' }
    return ''
}

# ---------- processo de administrador ----------
function Read-PedidoAjustes([string]$B64) {
    try { $j = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($B64)) | ConvertFrom-Json } catch { throw 'Pedido ilegível.' }
    $acao = [string](Get-Valor $j 'acao' '')
    if ($acao -cnotin 'salvar', 'wallpaper', 'soltar-wallpaper', 'renomear', 'netplwiz') { throw "Ação desconhecida: $acao" }
    switch ($acao) {
        'salvar'    { Test-ConfigLocal $j.local }
        'renomear'  { $m = Test-NomePC ([string]$j.nome); if ($m) { throw $m } }
        'wallpaper' {
            if ([string]$j.estilo -notin $script:EstilosWall) { throw 'Estilo de wallpaper inválido.' }
            if ([string]$j.imagem -notmatch '^[A-Za-z]:\\[^"<>|*?]+$') { throw 'Caminho de imagem inválido (use um disco local).' }
            foreach ($b in 'fixar', 'bloqueio', 'reaplicar') { if ($j.$b -isnot [bool]) { throw 'Opção de wallpaper inválida.' } }
        }
    }
    return $j
}
function Get-TextoPedido($J) {
    switch ($J.acao) {
        'salvar'           { "Salvar as configurações do ArrumaPC neste PC?`n`nOpções diferentes do padrão: $(@($J.local.PSObject.Properties.Name) -join ', ')" }
        'wallpaper'        { "Salvar este wallpaper no PC?`n`n$($J.imagem)`n`nFixar para todos: $(if ($J.fixar) { 'sim' } else { 'não' })   Tela de bloqueio: $(if ($J.bloqueio) { 'sim' } else { 'não' })" }
        'soltar-wallpaper' { 'Deixar os usuários escolherem o wallpaper de novo?' }
        'renomear'         { "Renomear este PC de '$env:COMPUTERNAME' para '$($J.nome)'?`n`nSó vale depois de reiniciar. Se o Veyon usa o nome do PC, atualize a lista dele." }
        'netplwiz'         { "Restaurar a caixa 'Os usuários devem digitar um nome de usuário e senha' e abrir o netplwiz?" }
    }
}
function Invoke-PedidoAjustes($J) {
    # Já validado e confirmado
    switch ($J.acao) {
        'salvar' {
            $atual = Read-ConfigLocal
            $novo = $J.local
            # O wallpaper tem a própria ação: "salvar" não mexe nele
            if ($atual -and (Get-Valor $atual 'wallpaper' $null)) { $novo | Add-Member -NotePropertyName wallpaper -NotePropertyValue $atual.wallpaper -Force } else { $novo.PSObject.Properties.Remove('wallpaper') }
            Save-ConfigLocal $novo
            $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
            Set-TeclaMenu $cfg.TeclaDeAtalho
        }
        'wallpaper' {
            $nome = Convert-Wallpaper $J.imagem (Get-PastaWall)
            $l = Read-ConfigLocal; if ($null -eq $l) { $l = New-Object psobject }
            $l | Add-Member -NotePropertyName wallpaper -NotePropertyValue ([pscustomobject]@{ arquivo = $nome; estilo = [string]$J.estilo; fixar = $J.fixar; bloqueio = $J.bloqueio; reaplicar = $J.reaplicar }) -Force
            Save-ConfigLocal $l
            if ($J.fixar) { Set-WallpaperFixo (Join-Path (Get-PastaWall) $nome) $J.bloqueio } else { Clear-WallpaperFixo }
        }
        'soltar-wallpaper' {
            Clear-WallpaperFixo
            $l = Read-ConfigLocal
            if ($l -and (Get-Valor $l 'wallpaper' $null)) { $l.wallpaper | Add-Member -NotePropertyName fixar -NotePropertyValue $false -Force; Save-ConfigLocal $l }
        }
        'renomear' {
            if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { throw 'Este PC está num domínio: o nome precisa ser trocado pelo administrador do domínio.' }
            Rename-Computer -NewName ([string]$J.nome) -Force -ErrorAction Stop -WarningAction SilentlyContinue
        }
        'netplwiz' {
            $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device'
            if (-not (Test-Path -LiteralPath $k)) { [void](New-Item -Path $k -Force) }
            [void](New-ItemProperty -LiteralPath $k -Name DevicePasswordLessBuildVersion -Value 0 -PropertyType DWord -Force)
            Start-Process -FilePath (Join-Path $script:Pastas.Windows 'System32\netplwiz.exe')
        }
    }
}
function Invoke-ModoConfigAdmin([string]$B64) {
    # Ponto de entrada /config-admin. Saída: 0 feito, 1 erro, 3 cancelado
    Add-Type -AssemblyName PresentationFramework
    try {
        if (-not (Test-Admin)) { throw 'Esta ação precisa de administrador.' }
        Initialize-Nativo; Initialize-Pastas; New-Contexto $null $false $null
        $j = Read-PedidoAjustes $B64
        if ([Windows.MessageBox]::Show((Get-TextoPedido $j), 'Arruma PC (administrador)', 'YesNo', 'Question', 'No') -ne 'Yes') { exit 3 }
        Invoke-PedidoAjustes $j
        exit 0
    } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'Arruma PC', 'OK', 'Warning'); exit 1 }
}
function Invoke-AjustesElevado([string]$Json) {
    # Lado do usuário: chama o administrador e espera. Devolve um texto curto.
    $j = $Json | ConvertFrom-Json
    if ($j.acao -eq 'salvar' -and -not (Test-Instalado)) {
        # Sem instalação não há o que proteger: grava ao lado do programa (pendrive)
        $l = $j.local
        $atual = Read-ConfigLocal
        if ($atual -and (Get-Valor $atual 'wallpaper' $null)) { $l | Add-Member -NotePropertyName wallpaper -NotePropertyValue $atual.wallpaper -Force }
        Save-ConfigLocal $l
        return 'Salvo ao lado do programa (o ArrumaPC não está instalado neste PC).'
    }
    $sc = Get-ScriptElevado
    if (-not [IO.File]::Exists((Join-Path (Split-Path $sc) 'modulos\ajustes.ps1'))) { throw 'A versão instalada neste PC é antiga. Rode o Instalar.bat desta versão primeiro.' }
    $b = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Json))
    if ($b.Length -gt 24000) { throw 'Configuração grande demais para enviar ao administrador.' }
    $pi = New-Object Diagnostics.ProcessStartInfo
    $pi.FileName = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $pi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$sc`" /config-admin $b"
    $pi.UseShellExecute = $true; $pi.WindowStyle = 'Hidden'
    if (-not (Test-Admin)) { $pi.Verb = 'runas' }
    try { $p = [Diagnostics.Process]::Start($pi) } catch { throw 'O pedido de administrador foi recusado. Nada foi alterado.' }
    while (-not $p.HasExited) { Start-Sleep -Milliseconds 300; if (Test-Cancelado) { return 'Parei de esperar.' } }
    switch ($p.ExitCode) { 0 { return 'Feito.' } 3 { throw 'Cancelado. Nada foi alterado.' } default { throw 'O administrador não conseguiu concluir.' } }
}

# ---------- atalhos da área de trabalho ----------
function Get-AppsAtalho {
    # Programas do Menu Iniciar (com .exe) e apps da Loja
    $vistos = @{}; $l = New-Object Collections.ArrayList
    $ws = New-Object -ComObject WScript.Shell
    foreach ($d in [Environment]::GetFolderPath('CommonStartMenu'), [Environment]::GetFolderPath('StartMenu')) {
        if (-not [IO.Directory]::Exists($d)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $d -Recurse -Filter *.lnk -ErrorAction SilentlyContinue)) {
            try { $s = $ws.CreateShortcut($f.FullName); $t = [string]$s.TargetPath } catch { continue }
            if ($t -notmatch '\.exe$' -or $s.Arguments -or -not [IO.File]::Exists($t) -or $f.BaseName -match '(?i)uninstall|desinstalar|readme') { continue }
            if ($vistos.ContainsKey($t.ToLowerInvariant())) { continue }
            $vistos[$t.ToLowerInvariant()] = 1
            [void]$l.Add([pscustomobject]@{ Nome = $f.BaseName; Exe = $t; AppId = ''; Detalhe = $t })
        }
    }
    try {
        foreach ($a in @(Get-StartApps)) {
            if ($a.AppID -match $script:RxAppId) { [void]$l.Add([pscustomobject]@{ Nome = $a.Name; Exe = ''; AppId = $a.AppID; Detalhe = 'Loja da Microsoft' }) }
        }
    } catch { }
    return , @($l | Sort-Object Nome)
}
function ConvertTo-CaminhoPortatil([string]$Exe) {
    # Troca o começo por variável, para valer em outros PCs e contas
    foreach ($v in 'LOCALAPPDATA', 'APPDATA', 'ProgramFiles(x86)', 'ProgramFiles', 'USERPROFILE', 'SystemRoot') {
        $x = [Environment]::GetEnvironmentVariable($v)
        if ($x -and $Exe.StartsWith("$x\", [StringComparison]::OrdinalIgnoreCase)) { return "%$v%" + $Exe.Substring($x.Length) }
    }
    return $Exe
}

# ---------- logs do sistema ----------
$script:ExplicaEventos = @{
    'Microsoft-Windows-Kernel-Power|41'               = 'O PC desligou sem avisar: falta de energia, botão segurado, travamento ou superaquecimento.'
    'Microsoft-Windows-WER-SystemErrorReporting|1001' = 'Tela azul. Se repetir, suspeite de driver ou memória.'
    'BugCheck|1001'                                   = 'Tela azul. Se repetir, suspeite de driver ou memória.'
    'Display|4101'                                    = 'O driver de vídeo travou e voltou. Atualize o driver ou veja a temperatura da placa.'
    'disk|7'                                          = 'O disco tem um bloco com defeito. Faça backup logo.'
    'disk|51'                                         = 'Erro ao ler ou gravar no disco. Veja o cabo e a saúde do disco.'
    'disk|153'                                        = 'O disco demorou e o Windows tentou de novo. Veja cabo, porta e saúde do disco.'
    'Application Error|1000'                          = 'Um programa fechou sozinho.'
    'Application Hang|1002'                           = 'Um programa parou de responder e foi fechado.'
    'EventLog|6008'                                   = 'O último desligamento foi inesperado.'
    'Service Control Manager|7000'                    = 'Um serviço do Windows não conseguiu iniciar.'
    'Service Control Manager|7031'                    = 'Um serviço do Windows parou sozinho.'
    'Microsoft-Windows-DistributedCOM|10016'          = 'Aviso de permissão comum do Windows. Normalmente pode ignorar.'
}
function Get-ResumoEventos([int]$Dias) {
    if ($Dias -notin 7, 30) { $Dias = 7 }
    $de = (Get-Date).AddDays(-$Dias)
    $filtros = @(
        @{ LogName = 'System'; Level = 1, 2; StartTime = $de }, @{ LogName = 'Application'; Level = 1, 2; StartTime = $de },
        # Estes o Windows grava só como "aviso", mas são importantes
        @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101; Level = 3; StartTime = $de },
        @{ LogName = 'System'; ProviderName = 'disk'; Id = 7, 51, 153; Level = 3; StartTime = $de },
        @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = 3; StartTime = $de })
    $g = @{}; $falhas = @(); $cheio = $false
    foreach ($f in $filtros) {
        $ev = @()
        try { $ev = @(Get-WinEvent -FilterHashtable $f -MaxEvents 4000 -ErrorAction Stop) }
        catch { if ($_.FullyQualifiedErrorId -notmatch 'NoMatchingEventsFound|NoMatchingProvidersFound' -and $_.CategoryInfo.Category -ne 'ObjectNotFound') { $falhas += "$($f.LogName): $($_.Exception.Message)" } }
        if ($ev.Count -ge 4000) { $cheio = $true }
        foreach ($e in $ev) {
            $extra = ''
            if ($e.ProviderName -in 'Application Error', 'Application Hang' -and $e.Properties.Count) { $extra = [string]$e.Properties[0].Value }
            $k = "$($e.ProviderName)|$($e.Id)|$extra"
            if (-not $g.ContainsKey($k)) {
                $ex = [string]$script:ExplicaEventos["$($e.ProviderName)|$($e.Id)"]
                if (-not $ex -and $e.ProviderName -eq 'Microsoft-Windows-WHEA-Logger') { $ex = 'O hardware relatou um erro (processador, memória, placa ou PCI Express).' }
                if (-not $ex) { try { $ex = (([string]$e.Message) -split "`r?`n")[0]; if ($ex.Length -gt 160) { $ex = $ex.Substring(0, 157) + '…' } } catch { } }
                $g[$k] = [pscustomobject]@{ Origem = $(if ($extra) { "$($e.ProviderName): $extra" } else { $e.ProviderName }); Id = $e.Id; Log = $e.LogName; Quantos = 0; Ultimo = $e.TimeCreated; Texto = $ex; Conhecido = [bool]$script:ExplicaEventos["$($e.ProviderName)|$($e.Id)"] -or $e.ProviderName -eq 'Microsoft-Windows-WHEA-Logger'; Critico = ($e.Level -eq 1) }
            }
            $x = $g[$k]; $x.Quantos++; if ($e.TimeCreated -gt $x.Ultimo) { $x.Ultimo = $e.TimeCreated }
        }
    }
    $dump = ''
    $pd = Join-Path $script:Pastas.Windows 'Minidump'
    if (-not [IO.Directory]::Exists($pd)) { $dump = 'Nenhum dump de tela azul.' }
    else {
        try { $n = [IO.Directory]::GetFiles($pd, '*.dmp').Count; $dump = $(if ($n) { "$n dump(s) de tela azul em $pd." } else { 'Nenhum dump de tela azul.' }) }
        catch { $dump = "A pasta $pd existe, mas só administrador pode ver se há dumps." }
    }
    $l = @($g.Values | Sort-Object @{ E = 'Critico'; Descending = $true }, @{ E = 'Conhecido'; Descending = $true }, @{ E = 'Quantos'; Descending = $true })
    return @{ Dias = $Dias; Itens = $l; Dump = $dump; Falhas = $falhas; Cheio = $cheio }
}
function Get-TextoEventos($R) {
    $t = @("ArrumaPC - logs do sistema", "PC: $env:COMPUTERNAME   Gerado em: $(Get-Date -Format 'dd/MM/yyyy HH:mm')   Últimos $($R.Dias) dias", $R.Dump)
    if ($R.Cheio) { $t += 'Havia eventos demais: só os mais recentes foram contados.' }
    $t += @($R.Falhas | ForEach-Object { "Não consegui ler: $_" }) + ''
    foreach ($i in $R.Itens) { $t += "$($i.Quantos)x  $($i.Origem) (evento $($i.Id), $($i.Log))  último: $($i.Ultimo.ToString('dd/MM/yyyy HH:mm'))$(if ($i.Critico) { '  CRÍTICO' })"; $t += "     $($i.Texto)" }
    if (-not @($R.Itens).Count) { $t += 'Nenhum erro no período.' }
    return ($t -join "`r`n")
}

# ---------- tecla de atalho ----------
# Atalhos que só valem DENTRO dos programas (o Windows não detecta). Editável em "atalhosConhecidos" no config.json.
# Android Studio, IntelliJ e Chrome: conferidos nas páginas oficiais. Adobe, Unity e Blender: os mais comuns.
$script:ConhecidosPadrao = [ordered]@{
    'Android Studio / IntelliJ' = @('Ctrl+Alt+Y', 'Ctrl+Alt+S', 'Ctrl+Alt+H', 'Ctrl+Alt+B', 'Ctrl+Alt+O', 'Ctrl+Alt+L', 'Ctrl+Alt+I', 'Ctrl+Alt+T', 'Ctrl+Alt+N', 'Ctrl+Alt+M', 'Ctrl+Alt+V', 'Ctrl+Alt+F', 'Ctrl+Alt+C', 'Ctrl+Alt+P', 'Ctrl+Alt+Z', 'Ctrl+Alt+R', 'Ctrl+Alt+A', 'Ctrl+Alt+F5', 'Ctrl+Alt+F7', 'Ctrl+Alt+F8', 'Ctrl+Alt+F9', 'Ctrl+Alt+F10',
        'Ctrl+Shift+A', 'Ctrl+Shift+F', 'Ctrl+Shift+R', 'Ctrl+Shift+N', 'Ctrl+Shift+E', 'Ctrl+Shift+J', 'Ctrl+Shift+W', 'Ctrl+Shift+M', 'Ctrl+Shift+I', 'Ctrl+Shift+H', 'Ctrl+Shift+B', 'Ctrl+Shift+T', 'Ctrl+Shift+K', 'Ctrl+Shift+U', 'Ctrl+Shift+Z', 'Ctrl+Shift+C', 'Ctrl+Shift+V', 'Ctrl+Shift+D', 'Ctrl+Shift+F2', 'Ctrl+Shift+F7', 'Ctrl+Shift+F8', 'Ctrl+Shift+F9', 'Ctrl+Shift+F11', 'Ctrl+Shift+F12',
        'Ctrl+Alt+Shift+S', 'Ctrl+Alt+Shift+N', 'Ctrl+Alt+Shift+T', 'Ctrl+Alt+Shift+I', 'Ctrl+Alt+Shift+J', 'Ctrl+Alt+Shift+V', 'Ctrl+Alt+Shift+C', 'Ctrl+Alt+Shift+F8')
    'Chrome'    = @('Ctrl+Shift+N', 'Ctrl+Shift+T', 'Ctrl+Shift+W', 'Ctrl+Shift+B', 'Ctrl+Shift+O', 'Ctrl+Shift+G', 'Ctrl+Shift+J', 'Ctrl+Shift+M', 'Ctrl+Shift+D', 'Ctrl+Shift+R', 'Ctrl+Shift+H', 'Ctrl+Shift+I', 'Ctrl+Shift+C')
    'Photoshop' = @('Ctrl+Alt+I', 'Ctrl+Alt+C', 'Ctrl+Alt+Z', 'Ctrl+Alt+G', 'Ctrl+Alt+F', 'Ctrl+Alt+A', 'Ctrl+Alt+R', 'Ctrl+Alt+S', 'Ctrl+Alt+E', 'Ctrl+Alt+J', 'Ctrl+Alt+T', 'Ctrl+Shift+I', 'Ctrl+Shift+N', 'Ctrl+Shift+E', 'Ctrl+Shift+S', 'Ctrl+Shift+U', 'Ctrl+Shift+X', 'Ctrl+Shift+C', 'Ctrl+Shift+V', 'Ctrl+Shift+A', 'Ctrl+Shift+K', 'Ctrl+Shift+T', 'Ctrl+Shift+J', 'Ctrl+Alt+Shift+E', 'Ctrl+Alt+Shift+S', 'Ctrl+Alt+Shift+K', 'Ctrl+Alt+Shift+W', 'Ctrl+Alt+Shift+I', 'Ctrl+Alt+Shift+V', 'Ctrl+Alt+Shift+T', 'Ctrl+Alt+Shift+N')
    'Premiere'  = @('Ctrl+Alt+N', 'Ctrl+Alt+K', 'Ctrl+Alt+V', 'Ctrl+Alt+S', 'Ctrl+Alt+W', 'Ctrl+Shift+K', 'Ctrl+Shift+V', 'Ctrl+Shift+D', 'Ctrl+Shift+E', 'Ctrl+Shift+S', 'Ctrl+Shift+A', 'Ctrl+Shift+L', 'Ctrl+Alt+Shift+V')
    'Unity'     = @('Ctrl+Shift+N', 'Ctrl+Shift+F', 'Ctrl+Shift+P', 'Ctrl+Shift+B', 'Ctrl+Shift+S', 'Ctrl+Shift+A', 'Ctrl+Shift+C', 'Ctrl+Shift+V', 'Ctrl+Alt+P', 'Ctrl+Alt+F')
    'Blender'   = @('Ctrl+Alt+Q', 'Ctrl+Alt+S', 'Ctrl+Shift+S', 'Ctrl+Shift+C', 'Ctrl+Shift+B', 'Ctrl+Shift+Z', 'Ctrl+Shift+M', 'Ctrl+Shift+R', 'Ctrl+Alt+Shift+C')
}
$script:CandidatasTecla = @('Ctrl+Alt+F6', 'Ctrl+Alt+F2', 'Ctrl+Alt+Shift+A', 'Ctrl+Alt+Shift+P', 'Ctrl+Alt+Shift+L', 'Ctrl+Alt+Shift+M', 'Ctrl+Alt+Shift+H', 'Ctrl+Alt+Shift+F6', 'Ctrl+Alt+Shift+F9', 'Ctrl+Alt+Shift+Y', 'Ctrl+Alt+Shift+U', 'Ctrl+Alt+Shift+Z', 'Ctrl+Alt+Shift+F10')

function ConvertTo-Tecla([string]$Texto) {
    # "Ctrl+Alt+F6" -> @{ Texto; Mods; Vk }. Só o que o .lnk aceita.
    $c = $false; $a = $false; $s = $false; $t = ''
    foreach ($p in @($Texto -split '\+' | ForEach-Object { $_.Trim() })) {
        switch -Regex ($p) {
            '^(?i:ctrl|control)$' { $c = $true; break }
            '^(?i:alt)$'          { $a = $true; break }
            '^(?i:shift)$'        { $s = $true; break }
            '^(?i:win|windows)$'  { throw 'A tecla Win não é aceita em atalhos.' }
            default { if ($t) { throw "Combinação inválida: '$Texto'" }; $t = $p.ToUpperInvariant() }
        }
    }
    $vk = 0
    if ($t -cmatch '^[A-Z0-9]$') { $vk = [int][char]$t }
    elseif ($t -cmatch '^F([1-9]|1[0-9]|2[0-4])$') { $vk = 0x6F + [int]$Matches[1] }
    else { throw 'Use uma letra, um número ou F1 a F24.' }
    if (-not $c -and -not $a) { throw 'Use Ctrl ou Alt junto (tecla sozinha ou só com Shift não vale).' }
    $m = 0; if ($a) { $m = $m -bor 1 }; if ($c) { $m = $m -bor 2 }; if ($s) { $m = $m -bor 4 }
    $n = @(); if ($c) { $n += 'Ctrl' }; if ($a) { $n += 'Alt' }; if ($s) { $n += 'Shift' }
    return @{ Texto = (($n + $t) -join '+'); Mods = $m; Vk = $vk; Ctrl = $c; Alt = $a; Shift = $s }
}
function Get-TeclasLnk {
    # Atalhos .lnk com tecla: Área de Trabalho e Menu Iniciar de todos os usuários (o que der para ler)
    $r = @{}; $ws = New-Object -ComObject WScript.Shell
    $ds = @([Environment]::GetFolderPath('CommonDesktopDirectory'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonStartMenu'), [Environment]::GetFolderPath('StartMenu'))
    foreach ($p in @(Get-ChildItem -LiteralPath (Split-Path $env:PUBLIC) -Directory -ErrorAction SilentlyContinue)) { $ds += "$($p.FullName)\Desktop"; $ds += "$($p.FullName)\AppData\Roaming\Microsoft\Windows\Start Menu" }
    foreach ($d in @($ds | Where-Object { $_ } | Select-Object -Unique)) {
        foreach ($f in @(Get-ChildItem -LiteralPath $d -Recurse -Filter *.lnk -ErrorAction SilentlyContinue)) {
            try { $h = [string]$ws.CreateShortcut($f.FullName).Hotkey; if (-not $h) { continue }; $k = (ConvertTo-Tecla $h).Texto } catch { continue }
            if (-not $r.ContainsKey($k)) { $r[$k] = $f.FullName }
        }
    }
    return $r
}
function Test-Tecla([string]$Texto, $Lnks, $Conhecidos) {
    # @{ Cor = verde|amarelo|vermelho; Texto = motivo }
    Initialize-Ajustes
    try { $k = ConvertTo-Tecla $Texto } catch { return @{ Cor = 'vermelho'; Texto = $_.Exception.Message } }
    $t = $k.Texto
    if ($t -in 'Alt+F4', 'Ctrl+F4', 'Alt+F6', 'Ctrl+Alt+F4') { return @{ Cor = 'vermelho'; Texto = 'Reservada pelo Windows.' } }
    if (-not ($k.Ctrl -and ($k.Alt -or $k.Shift)) -and -not ($k.Alt -and $k.Shift)) { return @{ Cor = 'vermelho'; Texto = 'Com um modificador só ela já é usada por quase todo programa.' } }
    $dono = [string]$Lnks[$t]
    if ($dono -and $dono -ieq $script:LnkMenu) { return @{ Cor = 'atual'; Texto = 'É o atalho atual do ArrumaPC.' } }
    if ($dono) { return @{ Cor = 'vermelho'; Texto = "Em uso pelo atalho '$([IO.Path]::GetFileNameWithoutExtension($dono))'." } }
    $e = [ArrumaPC.TeclaGlobal]::Testar($k.Mods, $k.Vk)
    if ($e -eq 1409) { return @{ Cor = 'vermelho'; Texto = 'Em uso: outro programa já registrou no Windows.' } }
    if ($e) { return @{ Cor = 'vermelho'; Texto = "O Windows recusou (erro $e)." } }
    $q = @(foreach ($n in $Conhecidos.Keys) { if ($Conhecidos[$n] -contains $t) { $n } })
    if ($q.Count) { return @{ Cor = 'amarelo'; Texto = "Conflita com: $($q -join ', ')." } }
    if ($k.Ctrl -and $k.Alt) { $d = [ArrumaPC.TeclaGlobal]::Digita($k.Vk, $k.Shift); if ($d) { return @{ Cor = 'amarelo'; Texto = "Neste teclado ela digita '$d' (AltGr)." } } }
    return @{ Cor = 'verde'; Texto = 'Disponível.' }
}
function Get-SugestoesTecla($Lnks, $Conhecidos) { return @($script:CandidatasTecla | Where-Object { (Test-Tecla $_ $Lnks $Conhecidos).Cor -eq 'verde' } | Select-Object -First 10) }
function Set-TeclaMenu([string]$Tecla) {
    if (-not [IO.File]::Exists($script:LnkMenu)) { return }
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($script:LnkMenu)
    $n = (ConvertTo-Tecla $Tecla).Texto
    try { if ((ConvertTo-Tecla ([string]$l.Hotkey)).Texto -eq $n) { return } } catch { }
    $l.Hotkey = $n
    $l.Save()
}

# ---------- atualização automática (tarefa diária do SYSTEM, sem parâmetros) ----------
function Invoke-AtualizacaoAutomatica {
    if (-not (Test-Admin)) { exit 5 }
    $estado = Join-Path (Join-Path $env:ProgramFiles 'ArrumaPC') 'estado'
    $tmp = Join-Path $estado 'tmp'
    [void][IO.Directory]::CreateDirectory($tmp)
    $env:TEMP = $tmp; $env:TMP = $tmp
    $log = Join-Path $estado 'atualizacao.log'
    $nota = { param($t) try { if ([IO.File]::Exists($log) -and (New-Object IO.FileInfo $log).Length -gt 200KB) { [IO.File]::Delete($log) }; [IO.File]::AppendAllText($log, "$(Get-Date -Format s) $t`r`n") } catch { } }
    try {
        Initialize-Nativo; Initialize-Pastas; New-Contexto $null $false $null
        $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
        # Mantém a tecla do atalho do Menu Iniciar igual à do config (ex.: troca do padrão F6 para Ctrl+Alt+L na 1.2)
        try { Set-TeclaMenu $cfg.TeclaDeAtalho } catch { & $nota "Tecla de atalho: $($_.Exception.Message)" }
        if (-not $cfg.AtualizacaoAuto -or -not $cfg.GitHub) { exit 0 }
        $outros = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'ArrumaPC\.ps1' })
        if ($outros.Count) { & $nota 'O app estava aberto; tento amanhã.'; exit 0 }
        & $nota (Update-PeloGitHubProtegido $cfg).texto
    } catch { & $nota "Falhou: $($_.Exception.Message)"; exit 1 }
}
