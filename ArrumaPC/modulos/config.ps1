# =====================================================================
#  CONFIGURAÇÃO
# =====================================================================
# Padrões usados quando o config.json (antigo) ainda não tem a chave.
$script:TiposPadrao = @'
[
  { "nome": "Unity", "cor": "#4FC3F7", "deteccao": "pasta", "pastas": ["Assets", "ProjectSettings"], "processos": ["Unity", "Unity Hub"] },
  { "nome": "Android Studio", "cor": "#81C784", "deteccao": "pasta", "pastas": ["app"], "qualquerArquivo": ["settings.gradle", "settings.gradle.kts"], "processos": ["studio64", "adb", "emulator", "qemu-system-*", "java:gradle"] },
  { "nome": "Unreal", "cor": "#B0BEC5", "deteccao": "pasta", "qualquerArquivo": ["*.uproject"], "processos": ["UnrealEditor", "UE4Editor", "ShaderCompileWorker", "zenserver"] },
  { "nome": "Godot", "cor": "#64B5F6", "deteccao": "pasta", "qualquerArquivo": ["project.godot"], "processos": ["Godot*"] },
  { "nome": "Adobe (pasta)", "cor": "#BA9BFF", "deteccao": "pasta", "qualquerArquivo": ["*.prproj", "*.aep"], "qualquerPasta": ["Adobe Premiere Pro*", "Adobe After Effects*"], "processos": ["Adobe Premiere Pro", "AfterFX", "Adobe Media Encoder"] },
  { "nome": "Visual Studio", "cor": "#CE93D8", "deteccao": "pasta", "qualquerArquivo": ["*.sln", "*.slnx", "*.csproj", "*.vcxproj"], "processos": ["devenv"] },
  { "nome": "Git", "cor": "#FF8A65", "deteccao": "pasta", "pastas": [".git"], "processos": [] },
  { "nome": "Blender", "cor": "#FFB74D", "deteccao": "arquivo", "arquivos": ["*.blend"], "extras": ["1", "2"], "processos": ["blender"] },
  { "nome": "Adobe", "cor": "#BA9BFF", "deteccao": "arquivo", "arquivos": ["*.psd", "*.psb", "*.ai", "*.prproj", "*.aep", "*.indd"], "processos": ["Photoshop", "Illustrator", "Adobe Premiere Pro", "AfterFX", "InDesign", "Adobe Media Encoder"] },
  { "nome": "Figma", "cor": "#F48FB1", "deteccao": "arquivo", "arquivos": ["*.fig"], "processos": ["Figma"] },
  { "nome": "Outros (só protege)", "cor": "#90A4AE", "deteccao": "pasta", "apagavel": false, "qualquerArquivo": ["package.json", "pyproject.toml", "requirements.txt", "CMakeLists.txt", "pubspec.yaml", "pom.xml", "build.gradle", "build.gradle.kts", "*.code-workspace"] },
  { "nome": "Pasta de editor (só protege)", "cor": "#90A4AE", "deteccao": "pasta", "apagavel": false, "qualquerPasta": [".hg", ".svn", ".idea", ".vs", ".vscode"] }
]
'@
$script:ExclusoesDiscoPadrao = @('Windows', 'Windows.old', 'Program Files', 'Program Files (x86)', 'ProgramData', '$*', 'System Volume Information',
    'Recovery', 'PerfLogs', 'AppData', '.android', '.gradle', '.nuget', '.vscode', 'node_modules', 'SteamLibrary', 'steamapps', 'Epic Games', 'XboxGames',
    'Riot Games', 'ArrumaPC*', '.*', '*\Users\Public\Documents\Adobe', '*\Android\Sdk', '*\Unity\Hub', '*\flutter\bin')
$script:PastasProjetosPadrao = @('{AreaDeTrabalho}', '{Documentos}', '{Downloads}', '{Imagens}', '{Videos}',
    '%USERPROFILE%\AndroidStudioProjects', '%USERPROFILE%\Unity Projects', '%USERPROFILE%\UnityProjects', '%USERPROFILE%\source\repos')
$script:CachesPadrao = @('%APPDATA%\Adobe\Common\Media Cache*', '%USERPROFILE%\.gradle\caches')
# Blender: sempre estes (vêm do código, porque a atualização não troca o config.json) + os extras de "cachesBlender" no config.
# Pastas documentadas pelo Blender: cache geral em %LOCALAPPDATA% e pasta do usuário por versão em %APPDATA%.
# Dentro da pasta por versão, só os __pycache__ (código Python compilado, que o Blender recria sozinho).
$script:CachesBlenderPadrao = @('%LOCALAPPDATA%\Blender Foundation\Blender\Cache',
    '%APPDATA%\Blender Foundation\Blender\*\scripts\addons\__pycache__',
    '%APPDATA%\Blender Foundation\Blender\*\scripts\addons\*\__pycache__',
    '%APPDATA%\Blender Foundation\Blender\*\extensions\*\*\__pycache__')
# Drivers que nunca são oferecidos para atualizar (nome com curinga + motivo). Editável em "driversBloqueados".
$script:DriversBloqueadosPadrao = @([pscustomobject]@{ nome = '*Wacom*'; motivo = 'As mesas CTL-471 e CTL-472 só funcionam juntas no driver 6.4.3-1.' })
$script:NavegadoresValidos = @('chrome', 'edge', 'firefox', 'brave', 'opera')

function Get-Valor($Objeto, [string]$Nome, $Padrao) {
    if ($null -ne $Objeto -and $null -ne $Objeto.PSObject.Properties[$Nome]) { return $Objeto.$Nome }
    return $Padrao
}
function Get-Inteiro($Objeto, [string]$Nome, [int]$Padrao, [int]$Min, [int]$Max) {
    $v = Get-Valor $Objeto $Nome $Padrao
    $n = 0
    if (-not [int]::TryParse("$v", [ref]$n) -or $n -lt $Min -or $n -gt $Max) {
        throw "config.json: '$Nome' deve ser um número inteiro entre $Min e $Max (está '$v')."
    }
    return $n
}
function Get-Logico($Objeto, [string]$Nome, [bool]$Padrao) {
    $v = Get-Valor $Objeto $Nome $Padrao
    if ($v -isnot [bool]) { throw "config.json: '$Nome' deve ser true ou false, sem aspas (está '$v')." }
    return $v
}
function Select-Preenchidos($Lista) { return @($Lista | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) }
function ConvertTo-Padroes($Lista) {
    return , ([Text.RegularExpressions.Regex[]]@(Select-Preenchidos $Lista | ForEach-Object { [ArrumaPC.Nativo]::Padrao([string]$_) }))
}

function ConvertTo-Regras($Tipos) {
    # Tipos de projeto do JSON -> objetos usados pela busca em C#
    $l = New-Object 'Collections.Generic.List[ArrumaPC.RegraTipo]'
    foreach ($t in @($Tipos)) {
        $nome = [string](Get-Valor $t 'nome' '')
        $det = [string](Get-Valor $t 'deteccao' 'pasta')
        if (-not $nome -or $det -notin 'pasta', 'arquivo') { throw "config.json: tipo de projeto inválido: '$nome' (deteccao deve ser 'pasta' ou 'arquivo')." }
        $r = New-Object ArrumaPC.RegraTipo
        $r.Nome = $nome
        $r.Cor = [string](Get-Valor $t 'cor' '#90A4AE')
        if ($r.Cor -notmatch '^#[0-9A-Fa-f]{6}$') { $r.Cor = '#90A4AE' }
        $r.EhPasta = ($det -eq 'pasta')
        $r.Apagavel = Get-Logico $t 'apagavel' $true
        $r.Pastas = ConvertTo-Padroes (Get-Valor $t 'pastas' @())
        $r.Arquivos = ConvertTo-Padroes (Get-Valor $t 'arquivos' @())
        $r.QualquerPasta = ConvertTo-Padroes (Get-Valor $t 'qualquerPasta' @())
        $r.QualquerArquivo = ConvertTo-Padroes (Get-Valor $t 'qualquerArquivo' @())
        $r.Extras = [string[]]@(Select-Preenchidos (Get-Valor $t 'extras' @()))
        $r.Processos = [string[]]@(Select-Preenchidos (Get-Valor $t 'processos' @()))
        # Um padrão "*" sozinho transformaria qualquer coisa em projeto
        foreach ($p in @(Get-Valor $t 'pastas' @()) + @(Get-Valor $t 'arquivos' @()) + @(Get-Valor $t 'qualquerPasta' @()) + @(Get-Valor $t 'qualquerArquivo' @())) {
            if ("$p".Trim() -match '^[*?.]+$') { throw "config.json: o tipo '$nome' tem um padrão amplo demais: '$p'." }
        }
        $l.Add($r)
    }
    return , $l.ToArray()
}

function Import-Config([string]$Arquivo, $Local) {
    # Config ausente ou quebrado = não roda. Melhor parar do que limpar com valores adivinhados.
    if (-not [IO.File]::Exists($Arquivo)) { throw "Não achei o config.json em '$Arquivo'." }
    try { $j = [IO.File]::ReadAllText($Arquivo, [Text.Encoding]::UTF8) | ConvertFrom-Json }
    catch { throw "O config.json está com erro de digitação (vírgula, aspas ou barra invertida simples?): $(($_.Exception.Message -split '[:{]')[0])" }
    if ($null -eq $j) { throw 'O config.json está vazio.' }
    # Por cima, o que foi salvo na janela de Configurações deste PC
    # 1.2: o atalho padrão voltou a ser Ctrl+Alt+L. PCs que ainda têm o padrão antigo (F6) no config.json mudam junto;
    # quem escolheu outro atalho nas Configurações (config.local.json, aplicado logo abaixo) continua com o seu.
    if ([string](Get-Valor $j 'teclaDeAtalho' '') -eq 'Ctrl+Alt+F6') { $j | Add-Member -NotePropertyName teclaDeAtalho -NotePropertyValue 'Ctrl+Alt+L' -Force }
    $j = Join-ConfigLocal $j $(if ($PSBoundParameters.ContainsKey('Local')) { $Local } else { Read-ConfigLocal })

    $area = Get-Valor $j 'areaDeTrabalho' $null
    $auto = Get-Valor $j 'tarefasAuto' $null
    $sis  = Get-Valor $j 'sistema' $null
    $int  = Get-Valor $j 'limpezaIntensa' $null
    $cfg = @{
        PastaInstalacao  = [string](Get-Valor $j 'pastaInstalacao' 'C:\Users\Public\ArrumaPC')
        TeclaDeAtalho    = [string](Get-Valor $j 'teclaDeAtalho' 'Ctrl+Alt+L')
        Dias             = Get-Inteiro $j 'diasInatividade' 90 1 3650
        DiasProjetos     = Get-Inteiro $j 'diasProjetos' 120 1 3650
        UsarLixeira      = Get-Logico  $j 'usarLixeira' $true
        DiasLogs         = Get-Inteiro $j 'diasRetencaoLogs' 30 1 3650
        SegundosResumo   = Get-Inteiro $j 'segundosResumoAuto' 10 1 600
        PastasLimpar     = Select-Preenchidos (Get-Valor $j 'pastasLimpar' @())
        PastasProjetos   = Select-Preenchidos (Get-Valor $j 'pastasProjetos' $script:PastasProjetosPadrao)
        Caches           = Select-Preenchidos (Get-Valor $j 'cachesFerramentas' $script:CachesPadrao)
        CachesBlender    = @(@($script:CachesBlenderPadrao) + @(Select-Preenchidos (Get-Valor $j 'cachesBlender' @())) | Select-Object -Unique)
        Exclusoes        = Select-Preenchidos (Get-Valor $j 'exclusoes' @())
        MostrarLixeira   = Get-Logico $area 'mostrarLixeira' $true
        OrganizarIcones  = Get-Logico $area 'organizarIcones' $true
        CantoInferior    = ([string](Get-Valor $area 'cantoDosProjetos' 'superior-direito') -eq 'inferior-direito')
        ExclusoesArea    = Select-Preenchidos (Get-Valor $area 'exclusoes' @())
        Atalhos          = @(Get-Valor $area 'atalhos' @())
        IdadeTempHoras   = Get-Inteiro (Get-Valor $j 'temporarios' $null) 'idadeMinimaHoras' 1 0 8760
        SisAreaPublica   = Get-Logico $sis 'areaPublica' $true
        SisWindowsTemp   = Get-Logico $sis 'windowsTemp' $true
        DiasQuarentena   = Get-Inteiro $sis 'diasQuarentena' 30 1 3650
        TempoMaximo      = Get-Inteiro $sis 'tempoMaximoSegundos' 300 30 3600
        DiasLixeira      = Get-Inteiro (Get-Valor $j 'lixeira' $null) 'diasParaEsvaziar' 7 0 3650
        NavegadoresCli   = Get-Logico $int 'permitirNavegadoresPorComando' $false
        Navegadores      = @(Select-Preenchidos (Get-Valor $int 'navegadores' $script:NavegadoresValidos) | ForEach-Object { "$_".ToLowerInvariant() } | Where-Object { $_ -in $script:NavegadoresValidos })
        GitHub           = [string](Get-Valor $j 'github' '')
        AtualizacaoAuto  = Get-Logico $j 'atualizacaoAutomatica' $true
        Modo             = ([string](Get-Valor $area 'modo' 'padrao')).ToLowerInvariant()
        Posicoes         = @(Get-Valor $area 'posicoes' @())
        Wallpaper        = Get-Valor $j 'wallpaper' $null
        TarefasAuto      = @{}
    }
    if ($cfg.GitHub -and $cfg.GitHub -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') { throw "config.json: 'github' deve ser no formato usuario/repositorio (está '$($cfg.GitHub)')." }
    $padrao = @{ areaDeTrabalho = $false; downloadsEDocumentos = $false; projetosAntigos = $true; cachesFerramentas = $false; temporarios = $false
                 cachesBlender = $false; lixoUnreal = $false; cacheUnreal = $false
                 prefetch = (Get-Logico $sis 'prefetch' $true); esvaziarLixeira = $false }
    foreach ($t in $script:NomesTarefas.Keys) { $cfg.TarefasAuto[$t] = Get-Logico $auto $t $padrao[$t] }
    [ArrumaPC.Entrada]::UsarAcesso = Get-Logico $j 'considerarUltimoAcesso' $true
    foreach ($a in $cfg.Atalhos) {
        $n = [string](Get-Valor $a 'nome' '')
        if (-not $n -or $n.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { throw "config.json: nome de atalho inválido: '$n'." }
    }
    if ($cfg.Modo -notin $script:ModosArea) { throw "config.json: areaDeTrabalho.modo deve ser padrao, simples ou livre (está '$($cfg.Modo)')." }
    $cfg.AtalhosConhecidos = @{}
    $con = Get-Valor $j 'atalhosConhecidos' $null
    $pares = @{}
    if ($con) { foreach ($p in $con.PSObject.Properties) { $pares[$p.Name] = @($p.Value) } } else { foreach ($k in $script:ConhecidosPadrao.Keys) { $pares[$k] = $script:ConhecidosPadrao[$k] } }
    foreach ($k in $pares.Keys) { $cfg.AtalhosConhecidos[$k] = @(foreach ($x in $pares[$k]) { try { (ConvertTo-Tecla ([string]$x)).Texto } catch { } }) }
    $apps = Get-Valor $j 'apps' $null
    $cfg.MostrarApps = Get-Logico $apps 'mostrarMenu' $true
    $cfg.RxAppsProtegidos = ConvertTo-Padroes (Get-Valor $apps 'protegidos' $script:AppsProtegidosPadrao)
    $cfg.MostrarIntensa = Get-Logico $int 'mostrarMenu' $true
    $cfg.DriversBloqueados = @(foreach ($d in @(Get-Valor $j 'driversBloqueados' $script:DriversBloqueadosPadrao)) {
            $n = [string](Get-Valor $d 'nome' '')
            if (-not $n.Trim() -or $n.Trim() -match '^[*?]+$') { throw "config.json: driversBloqueados tem um nome vazio ou amplo demais: '$n'." }
            @{ Rx = [ArrumaPC.Nativo]::Padrao($n.Trim()); Nome = $n.Trim(); Motivo = [string](Get-Valor $d 'motivo' 'Bloqueado no config.') }
        })

    $tipos = Get-Valor $j 'tiposProjeto' $null
    if ($null -eq $tipos) { $tipos = $script:TiposPadrao | ConvertFrom-Json }
    $cfg.Regras = [ArrumaPC.RegraTipo[]](ConvertTo-Regras $tipos)

    # Exclusões: com "\" = caminho; sem "\" = nome em qualquer nível
    $cfg.RxNomes     = ConvertTo-Padroes @($cfg.Exclusoes | Where-Object { $_ -notmatch '\\' })
    $cfg.RxNomesArea = ConvertTo-Padroes @($cfg.ExclusoesArea | Where-Object { $_ -notmatch '\\' })
    $cfg.CaminhosExcluidos = @(@($cfg.Exclusoes) + @($cfg.ExclusoesArea) | Where-Object { $_ -match '\\' } | ForEach-Object {
            $c = [Environment]::ExpandEnvironmentVariables($_)
            foreach ($k in 'Downloads', 'Documentos', 'AreaDeTrabalho', 'Imagens', 'Videos') { $c = $c.Replace("{$k}", [string]$script:Pastas[$k]) }
            $c.TrimEnd('\')
        })
    # Busca no disco: as exclusões de segurança valem SEMPRE, mesmo se apagadas do config
    $disco = @($script:ExclusoesDiscoPadrao) + @(Select-Preenchidos (Get-Valor $int 'exclusoesDisco' @()))
    $cfg.RxDiscoNomes = ConvertTo-Padroes @($disco | Where-Object { $_ -notmatch '\\' })
    $cfg.RxDiscoCaminhos = ConvertTo-Padroes @($disco | Where-Object { $_ -match '\\' } | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') })
    $cfg.RxCaminhosExcluidos = ConvertTo-Padroes $cfg.CaminhosExcluidos
    return $cfg
}
