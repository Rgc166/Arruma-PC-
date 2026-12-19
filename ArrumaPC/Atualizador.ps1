<#
    Atualizador do ArrumaPC. Roda em processo separado: espera o app fechar, confere o zip,
    faz backup da versão atual, copia os arquivos novos (preservando config.json e logs\) e reabre.
    Se algo falhar no meio, restaura o backup sozinho.
    -SomenteFuncoes: só carrega as funções (o ArrumaPC e a tarefa do sistema usam assim).
#>
param(
    [Alias('Zip')][string]$ArquivoZip = '',
    [string]$Destinos = '',          # separados por |
    [int]$Esperar = 0,               # PID do ArrumaPC que precisa fechar antes
    [string]$Reabrir = '',           # ArrumaPC.bat a reabrir no fim
    [switch]$SomenteFuncoes
)
$ErrorActionPreference = 'Stop'

# Só estes nomes saem do zip. Nada de subpastas estranhas, "..", .exe ou .dll.
$script:NomePermitido = '^(ArrumaPC\.bat|ArrumaPC\.ps1|Atualizador\.ps1|Instalar\.bat|Desinstalar\.bat|README\.md|version\.json|config\.json|modulos/[A-Za-z0-9_-]{1,40}\.ps1|ajuda/[A-Za-z0-9_-]{1,40}\.png)$'

function Expand-ZipArruma([string]$Arquivo, [string]$Pasta) {
    # Extrai só o que é permitido e devolve a versão. Lança erro se o pacote não for válido.
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    if (-not [IO.File]::Exists($Arquivo)) { throw "Não achei o arquivo: $Arquivo" }
    [void][IO.Directory]::CreateDirectory((Join-Path $Pasta 'modulos'))
    [void][IO.Directory]::CreateDirectory((Join-Path $Pasta 'ajuda'))
    $z = [IO.Compression.ZipFile]::OpenRead($Arquivo)
    try {
        # Aceita os arquivos na raiz do zip ou dentro de uma pasta só (ex.: ArrumaPC/)
        $entrada = $z.Entries | Where-Object { $_.FullName.Replace('\', '/') -match '^([^/]+/)?version\.json$' } | Sort-Object { $_.FullName.Length } | Select-Object -First 1
        if (-not $entrada) { throw 'Este zip não é do ArrumaPC: falta o version.json.' }
        $pre = $entrada.FullName.Replace('\', '/') -replace 'version\.json$', ''
        $total = [long]0
        foreach ($e in $z.Entries) {
            $n = $e.FullName.Replace('\', '/')
            if (-not $n.StartsWith($pre, [StringComparison]::OrdinalIgnoreCase)) { continue }
            $n = $n.Substring($pre.Length)
            if ($n -notmatch $script:NomePermitido) { continue }
            $total += $e.Length
            if ($e.Length -gt 5MB -or $total -gt 30MB) { throw 'O zip tem arquivos grandes demais para ser o ArrumaPC.' }
            if ($n -like 'ajuda/*' -and $e.Length -gt 1536KB) { throw "Imagem do guia grande demais: $n" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $Pasta $n.Replace('/', '\')), $true)
        }
    } finally { $z.Dispose() }
    if (-not [IO.File]::Exists((Join-Path $Pasta 'ArrumaPC.ps1'))) { throw 'Este zip não é do ArrumaPC: falta o ArrumaPC.ps1.' }
    # Imagens do guia: só PNG de verdade (assinatura do arquivo), nada disfarçado
    foreach ($f in [IO.Directory]::GetFiles((Join-Path $Pasta 'ajuda'), '*')) {
        $cab = New-Object byte[] 8
        $fs = [IO.File]::OpenRead($f); try { [void]$fs.Read($cab, 0, 8) } finally { $fs.Dispose() }
        if (([BitConverter]::ToString($cab)) -ne '89-50-4E-47-0D-0A-1A-0A') { throw "O pacote tem uma imagem inválida: $([IO.Path]::GetFileName($f))." }
    }
    foreach ($f in [IO.Directory]::GetFiles($Pasta, '*.ps1', 'AllDirectories')) {
        $erros = $null; $tk = $null
        [void][Management.Automation.Language.Parser]::ParseFile($f, [ref]$tk, [ref]$erros)
        if (@($erros).Count) { throw "O pacote está corrompido: erro em $([IO.Path]::GetFileName($f))." }
    }
    $v = [string]([IO.File]::ReadAllText((Join-Path $Pasta 'version.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).versao
    if ($v -notmatch '^\d+\.\d+(\.\d+){0,2}$') { throw "O version.json do pacote tem uma versão inválida: '$v'." }
    return $v
}

function Test-LinkNoCaminho([string]$Pasta) {
    foreach ($p in @($Pasta, (Join-Path $Pasta 'modulos'), (Join-Path $Pasta 'ajuda'))) {
        if ([IO.Directory]::Exists($p) -and ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint)) { return $true }
    }
    return $false
}

function Get-ArquivosPacote([string]$Pasta) {
    return @([IO.Directory]::GetFiles($Pasta, '*', 'AllDirectories') | ForEach-Object { $_.Substring($Pasta.TrimEnd('\').Length + 1) } | Where-Object { $_.Replace('\', '/') -match $script:NomePermitido })
}

function Copy-Seguro([string]$De, [string]$Para) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Para))
    if ([IO.File]::Exists($Para)) { [IO.File]::SetAttributes($Para, 'Normal'); [IO.File]::Delete($Para) }
    [IO.File]::Copy($De, $Para)
}

function Install-Pacote([string]$Novo, [string[]]$Pastas) {
    # Aplica em cada destino com backup; se falhar, restaura TODOS os destinos já mexidos.
    $feitos = New-Object Collections.ArrayList
    try {
        foreach ($d in $Pastas) {
            if ($d -notmatch '^[A-Za-z]:\\.+\\?ArrumaPC[^\\]*$' -and -not [IO.File]::Exists((Join-Path $d 'ArrumaPC.ps1'))) { throw "Destino inválido: $d" }
            if (-not [IO.Directory]::Exists($d)) { throw "O destino não existe: $d" }
            if (Test-LinkNoCaminho $d) { throw "O destino é um atalho de pasta: $d" }
            $v = '0'
            try { $v = [string]([IO.File]::ReadAllText((Join-Path $d 'version.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).versao } catch { }
            if ($v -notmatch '^[\d.]+$') { $v = '0' }
            $bk = Join-Path $d "backup\versao-$v"
            if ([IO.Directory]::Exists($bk)) { $bk += '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') }
            [void][IO.Directory]::CreateDirectory($bk)
            foreach ($f in (Get-ArquivosPacote $d)) { if ($f -notlike 'backup\*') { Copy-Seguro (Join-Path $d $f) (Join-Path $bk $f) } }
            [void]$feitos.Add(@{ Destino = $d; Backup = $bk })
            foreach ($f in (Get-ArquivosPacote $Novo)) {
                # config.json é seu: nunca sobrescreve
                if ($f -ieq 'config.json' -and [IO.File]::Exists((Join-Path $d 'config.json'))) { continue }
                Copy-Seguro (Join-Path $Novo $f) (Join-Path $d $f)
            }
        }
    } catch {
        $erro = $_.Exception.Message
        $errosRollback = New-Object Collections.ArrayList
        foreach ($x in $feitos) {
            $anteriores = @(Get-ArquivosPacote $x.Backup)
            # Remove apenas arquivos permitidos que surgiram na tentativa; restaura os antigos em seguida.
            foreach ($f in (Get-ArquivosPacote $x.Destino)) {
                if ($f -in $anteriores) { continue }
                try { [IO.File]::Delete((Join-Path $x.Destino $f)) } catch { [void]$errosRollback.Add("${f}: $($_.Exception.Message)") }
            }
            foreach ($f in $anteriores) {
                try { Copy-Seguro (Join-Path $x.Backup $f) (Join-Path $x.Destino $f) }
                catch { [void]$errosRollback.Add("${f}: $($_.Exception.Message)") }
            }
        }
        if ($errosRollback.Count) { throw "A atualização falhou ($erro) e a restauração ficou incompleta: $($errosRollback -join '; ')" }
        throw "A atualização falhou e a versão anterior foi restaurada: $erro"
    }
    return @($feitos | ForEach-Object { $_.Backup })
}

if ($SomenteFuncoes) { return }

# ---------- execução em processo separado ----------
Add-Type -AssemblyName PresentationFramework
$adm = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$base = if ($adm -and [IO.Directory]::Exists("$env:ProgramFiles\ArrumaPC")) { "$env:ProgramFiles\ArrumaPC\estado" } else { $env:TEMP }
$tmp = Join-Path $base ('ArrumaPC-atualizar-' + [guid]::NewGuid().ToString('N'))
try {
    [void][IO.Directory]::CreateDirectory($tmp)
    if ($Esperar) { try { [void][Diagnostics.Process]::GetProcessById($Esperar).WaitForExit(60000) } catch { } }
    # Copia primeiro e confere a CÓPIA: ninguém troca o zip no meio do caminho
    $copia = Join-Path $tmp 'pacote.zip'
    [IO.File]::Copy($ArquivoZip, $copia)
    $novo = Join-Path $tmp 'novo'
    $v = Expand-ZipArruma $copia $novo
    $pastas = @($Destinos -split '\|' | Where-Object { $_ })
    if ($adm) {
        $r = [Windows.MessageBox]::Show("Atualizar o ArrumaPC para a versão $v?`n`n$($pastas -join "`n")", 'Arruma PC', 'YesNo', 'Question')
        if ($r -ne 'Yes') { exit 3 }
    }
    [void](Install-Pacote $novo $pastas)
    [void][Windows.MessageBox]::Show("ArrumaPC atualizado para a versão $v.", 'Arruma PC', 'OK', 'Information')
} catch {
    [void][Windows.MessageBox]::Show($_.Exception.Message, 'Arruma PC', 'OK', 'Warning')
} finally {
    if ([IO.Path]::GetFileName($tmp) -like 'ArrumaPC-atualizar-*') { try { [IO.Directory]::Delete($tmp, $true) } catch { } }
    # Pelo Explorer: reabre como usuário comum, mesmo que o atualizador seja administrador
    if ($Reabrir -and [IO.File]::Exists($Reabrir)) { Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList "`"$Reabrir`"" }
}
