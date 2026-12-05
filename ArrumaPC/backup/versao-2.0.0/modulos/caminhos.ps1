# =====================================================================
#  3. PASTAS E VALIDAÇÃO DE CAMINHOS
# =====================================================================
function Initialize-Pastas {
    # Sempre pela API do Windows: funciona com "Lab A" e com Documentos movido para outro disco
    $script:Pastas = @{
        AreaDeTrabalho = [ArrumaPC.Nativo]::PastaConhecida('B4BFCC3A-DB2C-424C-B029-7FE99A87C641')
        Downloads      = [ArrumaPC.Nativo]::PastaConhecida('374DE290-123F-4565-9164-39C4925E467B')
        Documentos     = [ArrumaPC.Nativo]::PastaConhecida('FDD39AD0-238F-46AF-ADB4-6C85480369C7')
        Imagens        = [ArrumaPC.Nativo]::PastaConhecida('33E28130-4E1E-4676-835A-98395C3BC3BB')
        Musicas        = [ArrumaPC.Nativo]::PastaConhecida('4BD8D571-6D19-48D3-BE97-422220080E43')
        Videos         = [ArrumaPC.Nativo]::PastaConhecida('18989B1D-99B5-455B-841C-AB7C74E4DDFC')
        AreaPublica    = [Environment]::GetFolderPath('CommonDesktopDirectory')
        Temp           = $env:TEMP
        Windows        = [Environment]::GetFolderPath('Windows')
        Protegida      = Join-Path $env:ProgramFiles 'ArrumaPC'
        Pedido         = Join-Path $env:ProgramData 'ArrumaPC\pedido.json'
        Local          = $env:LOCALAPPDATA
        Roaming        = $env:APPDATA
    }
    Update-Protegidas
}

function Update-Protegidas {
    # Pastas que nunca podem ser removidas
    $script:Protegidas = New-Object Collections.Generic.List[string]
    $p = $script:Pastas
    foreach ($x in @($p.AreaDeTrabalho, $p.Downloads, $p.Documentos, $p.Imagens, $p.Musicas, $p.Videos, $p.AreaPublica,
            $p.Windows, $p.Protegida, $env:USERPROFILE, $env:APPDATA, $env:LOCALAPPDATA, $env:PUBLIC, $env:ProgramData,
            $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:OneDrive, $script:PastaScript)) {
        if ($x) { $x = $x.TrimEnd('\'); if (-not $script:Protegidas.Contains($x)) { $script:Protegidas.Add($x) } }
    }
}

function Resolve-Pasta([string]$Texto) {
    # Troca apelidos e variáveis. Devolve $null se sobrar variável sem valor, curinga, rede etc.
    if ([string]::IsNullOrWhiteSpace($Texto)) { return $null }
    $t = $Texto
    foreach ($k in 'Downloads', 'Documentos', 'AreaDeTrabalho', 'Imagens', 'Videos') {
        if ($t -match "\{$k\}") {
            if (-not $script:Pastas[$k]) { return $null }
            $t = $t.Replace("{$k}", $script:Pastas[$k])
        }
    }
    $t = [Environment]::ExpandEnvironmentVariables($t)
    if ($t -match '[%{}*?]' -or $t -notmatch '^[A-Za-z]:\\') { return $null }
    try { $t = [IO.Path]::GetFullPath($t) } catch { return $null }
    if ($t.Length -le 3) { return $null }
    return $t.TrimEnd('\')
}

function Test-ContemProtegida([string]$Caminho) {
    foreach ($p in $script:Protegidas) {
        if ($p -ieq $Caminho -or [ArrumaPC.Nativo]::Dentro($p, $Caminho)) { return $true }
    }
    return $false
}

function Get-RaizSegura([string]$Caminho) {
    # Devolve o caminho REAL da pasta se ela puder ser limpa; senão lança o motivo.
    if ([string]::IsNullOrWhiteSpace($Caminho)) { throw 'caminho vazio' }
    $c = $Caminho.TrimEnd('\')
    if ($c -notmatch '^[A-Za-z]:\\.') { throw "caminho não permitido: '$Caminho'" }
    $e = [ArrumaPC.Nativo]::Ver($c)
    if ($null -eq $e -or -not $e.EhPasta) { throw "a pasta não existe: '$c'" }
    if ($e.EhLink) { throw "é um atalho de pasta (junction): '$c'" }
    $r = [ArrumaPC.Nativo]::CaminhoReal($c)
    if (-not $r -or $r -notmatch '^[A-Za-z]:\\.') { throw "não consegui confirmar o caminho real de '$c'" }
    foreach ($x in @($script:Pastas.Windows, $env:SystemRoot, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA)) {
        if ($x -and ($r -ieq $x -or [ArrumaPC.Nativo]::Dentro($r, $x))) { throw "pasta do sistema: '$r'" }
    }
    # Pastas que contêm o perfil, a Pública, o Windows... (ex.: C:\Users) são amplas demais
    foreach ($x in @($env:USERPROFILE, $env:PUBLIC, $script:Pastas.Windows, $env:ProgramFiles, $env:ProgramData)) {
        if ($x -and ($r -ieq $x -or [ArrumaPC.Nativo]::Dentro($x, $r))) { throw "pasta ampla demais: '$r'" }
    }
    if ($r -ieq $script:PastaScript) { throw "é a pasta do próprio ArrumaPC: '$r'" }
    return $r
}

function Get-TempSegura {
    # Só aceita um Temp que esteja dentro do AppData\Local do próprio usuário
    $t = $script:Pastas.Temp
    if ([string]::IsNullOrWhiteSpace($t)) { throw 'variável TEMP vazia' }
    $r = [ArrumaPC.Nativo]::CaminhoReal($t.TrimEnd('\'))
    $l = [ArrumaPC.Nativo]::CaminhoReal($env:LOCALAPPDATA)
    if (-not $r -or -not $l -or -not [ArrumaPC.Nativo]::Dentro($r, $l)) { throw "TEMP fora do lugar esperado: '$t'" }
    if ($r -notmatch '\\(Temp|Tmp)(\\\d+)?$') { throw "TEMP com nome inesperado: '$r'" }
    if ([ArrumaPC.Nativo]::Ver($r).EhLink) { throw "TEMP é um atalho de pasta: '$r'" }
    return $r
}

function Test-Excluido($Entrada, $Cfg, [switch]$Area) {
    $rx = if ($Area) { $Cfg.RxNomesArea } else { $Cfg.RxNomes }
    foreach ($r in $rx) { if ($r.IsMatch($Entrada.Nome)) { return $true } }
    foreach ($c in $Cfg.CaminhosExcluidos) {
        if ($Entrada.Caminho -like $c -or $Entrada.Caminho -like "$c\*") { return $true }
    }
    return $false
}

function Test-ContemExclusao([string]$Pasta, $Cfg) {
    # Uma exclusão por caminho lá dentro também protege a pasta inteira de ser removida de uma vez
    foreach ($c in $Cfg.CaminhosExcluidos) { if ([ArrumaPC.Nativo]::Dentro($c, $Pasta)) { return $true } }
    return $false
}

