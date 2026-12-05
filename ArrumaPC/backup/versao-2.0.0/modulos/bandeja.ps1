# =====================================================================
#  ESC, [x] E ÍCONE NA BANDEJA
# =====================================================================
# Regra: parado -> fecha. Trabalhando -> esconde, e o trabalho continua com ícone na bandeja.
# Ao terminar escondido: notificação com o resumo e o app se encerra sozinho (se não for reaberto).

function Initialize-Bandeja {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $u = $script:UI
    $u.Icone = New-Object Windows.Forms.NotifyIcon
    $exe = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\cleanmgr.exe'
    $u.Icone.Icon = $(try { [Drawing.Icon]::ExtractAssociatedIcon($exe) } catch { [Drawing.SystemIcons]::Application })
    $u.Icone.Text = 'Arruma PC'
    $u.Icone.Add_MouseClick({ Show-DaBandeja })
    $u.Icone.Add_BalloonTipClicked({ Show-DaBandeja })
    $u.SairEm = $null
    $u.W.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -eq 'Escape') { $e.Handled = $true; Request-Fechar }
        })
    $u.W.Add_Closing({
            param($s, $e)
            if ((& $script:UI.Ocupado) -and -not $script:UI.Forcar) { $e.Cancel = $true; Hide-NaBandeja }
        })
    $u.W.Add_Closed({
            try { $script:UI.Icone.Visible = $false; $script:UI.Icone.Dispose() } catch { }
            [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
        })
}

function Request-Fechar {
    # Usado pelo Esc e pelo [x]
    $u = $script:UI
    if ($u.sobre -and $u.sobre.Visibility -eq 'Visible') { Close-Sobre; return }       # Esc numa pergunta = cancelar
    if ($u.painelDrivers -and $u.painelDrivers.Visibility -eq 'Visible' -and -not (& $u.Ocupado)) { $u.painelDrivers.Visibility = 'Collapsed'; return }
    if (& $u.Ocupado) { Hide-NaBandeja } else { $u.W.Close() }
}

function Hide-NaBandeja {
    $u = $script:UI
    $u.SairEm = $null
    $u.Icone.Visible = $true
    $u.W.Hide()
    if (-not $u.AvisouBandeja) {
        $u.AvisouBandeja = $true
        $u.Icone.ShowBalloonTip(4000, 'Arruma PC', 'Continuo trabalhando aqui. Clique no ícone para reabrir.', 'Info')
    }
}

function Show-DaBandeja {
    $u = $script:UI
    if ($u.W.IsVisible) { return }
    $u.SairEm = $null
    $u.Icone.Visible = $false
    $u.W.Show()
    [void]$u.W.Activate()
}

function Set-TextoBandeja([string]$Texto) {
    # O Windows aceita no máximo 63 letras no tooltip
    $u = $script:UI
    if (-not $u.Icone -or -not $u.Icone.Visible) { return }
    $t = "Arruma PC: $Texto"
    if ($t.Length -gt 63) { $t = $t.Substring(0, 62) + '…' }
    $u.Icone.Text = $t
}

function Complete-Bandeja([string]$Titulo, [string]$Texto, [bool]$Ficar) {
    # O trabalho terminou. Se a janela está escondida: avisa e (se não precisar de você) encerra.
    $u = $script:UI
    if ($u.W.IsVisible) { return }
    if (-not $Texto) { $Texto = 'Terminei.' }
    $u.Icone.ShowBalloonTip(8000, $Titulo, $Texto, 'Info')
    Set-TextoBandeja $Titulo
    $u.SairEm = $(if ($Ficar) { (Get-Date).AddMinutes(15) } else { (Get-Date).AddSeconds(10) })
}

function Update-Bandeja {
    # Chamado pelo relógio da janela
    $u = $script:UI
    if ($script:Chamado -and $script:Chamado.WaitOne(0)) { if ($u.W.IsVisible) { [void]$u.W.Activate() } else { Show-DaBandeja } }
    if ($u.SairEm -and -not $u.W.IsVisible -and (Get-Date) -ge $u.SairEm -and -not (& $u.Ocupado)) { $u.SairEm = $null; $u.Forcar = $true; $u.W.Close() }
}

function Invoke-Janela($Janela) {
    # Show + Dispatcher (em vez de ShowDialog): assim a janela pode ser escondida sem encerrar
    $Janela.Show()
    [Windows.Threading.Dispatcher]::Run()
}

# ---------- perguntas e avisos por cima da janela ----------
$script:NomesSobre = @('sobre', 'sobreTitulo', 'sobreNumero', 'sobreTexto', 'sobreNao', 'sobreMeio', 'sobreSim', 'sobreDigite', 'sobreDica', 'sobreCaixa')
$script:XamlSobre = @'
   <Border x:Name="sobre" Grid.ColumnSpan="9" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed">
     <Border x:Name="sobreCaixa" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Destaque}" BorderThickness="1" CornerRadius="16" Width="470" MaxHeight="620" VerticalAlignment="Center" Padding="26,22">
       <StackPanel><TextBlock x:Name="sobreTitulo" FontSize="18" FontWeight="Bold" Foreground="{StaticResource Texto}" TextWrapping="Wrap"/>
         <TextBlock x:Name="sobreNumero" FontSize="34" FontWeight="Bold" Foreground="{StaticResource Destaque}" Margin="0,6,0,0"/>
         <ScrollViewer MaxHeight="330" VerticalScrollBarVisibility="Auto" Margin="0,8,0,16"><TextBlock x:Name="sobreTexto" FontSize="13" Foreground="{StaticResource Suave}" TextWrapping="Wrap" LineHeight="20"/></ScrollViewer>
         <StackPanel x:Name="sobreDica" Margin="0,0,0,14"><TextBlock x:Name="sobreDicaTexto" Text="Para confirmar, digite LIMPAR" Foreground="#FF9DAE" FontSize="13" Margin="0,0,0,6"/>
           <Border Background="#060E22" CornerRadius="10" BorderBrush="#7A3145" BorderThickness="1" Height="38"><TextBox x:Name="sobreDigite" Background="Transparent" BorderThickness="0" Foreground="White" CaretBrush="White" FontSize="15" VerticalContentAlignment="Center" Padding="10,0"/></Border></StackPanel>
         <UniformGrid Rows="1" Margin="-5,0"><Button x:Name="sobreNao" Margin="5,0" Style="{StaticResource BotaoFraco}" Content="Cancelar"/><Button x:Name="sobreMeio" Margin="5,0" Style="{StaticResource BotaoFraco}"/><Button x:Name="sobreSim" Margin="5,0" Style="{StaticResource Botao}" Content="Continuar"/></UniformGrid></StackPanel></Border></Border>
'@

function Initialize-Sobre {
    $u = $script:UI
    $u.sobreNao.Add_Click({ Close-Sobre })
    $u.sobreSim.Add_Click({
            $u = $script:UI
            if ($u.Palavra -and $u.sobreDigite.Text.Trim() -cne $u.Palavra) { return }
            $u.sobre.Visibility = 'Collapsed'; $u.Confirmando = ''
            $a = $u.AoConfirmar; $u.AoConfirmar = $null; $u.AoMeio = $null
            if ($a) { & $a }
        })
    $u.sobreMeio.Add_Click({
            $u = $script:UI
            $u.sobre.Visibility = 'Collapsed'; $u.Confirmando = ''
            $a = $u.AoMeio; $u.AoConfirmar = $null; $u.AoMeio = $null
            if ($a) { & $a }
        })
    $u.sobreDigite.Add_TextChanged({ $u = $script:UI; if ($u.Palavra) { $u.sobreSim.IsEnabled = ($u.sobreDigite.Text.Trim() -ceq $u.Palavra) } })
}

function Close-Sobre {
    $u = $script:UI
    $u.sobre.Visibility = 'Collapsed'
    $c = $u.Confirmando; $u.Confirmando = ''; $u.AoConfirmar = $null; $u.AoMeio = $null
    if ($c) {
        if ($u.etapa) { $u.etapa.Text = 'Nada foi alterado.' }
        if ($c -eq 'apps' -and $u.statusApps) { $u.statusApps.Text = 'Nenhum app foi desinstalado.' }
    }
}

function Show-Pergunta([string]$Tipo, [string]$Titulo, [string]$Numero, [string]$Texto, [string]$Sim, [string]$Perigo, [scriptblock]$AoConfirmar, [string]$Meio = '', [scriptblock]$AoMeio = $null) {
    # $Perigo: se preenchido, a pergunta fica vermelha, com Sim/Não e o foco começando no Não
    $u = $script:UI
    $u.Confirmando = $Tipo; $u.Palavra = ''; $u.AoConfirmar = $AoConfirmar; $u.AoMeio = $AoMeio
    $u.sobreTitulo.Text = $Titulo; $u.sobreNumero.Text = $Numero; $u.sobreTexto.Text = $Texto
    $u.sobreNumero.Visibility = $(if ($Numero) { 'Visible' } else { 'Collapsed' })
    $u.sobreNao.Visibility = 'Visible'; $u.sobreNao.Content = $(if ($Perigo) { 'Não' } else { 'Cancelar' })
    $u.sobreMeio.Visibility = $(if ($Meio) { 'Visible' } else { 'Collapsed' }); $u.sobreMeio.Content = $Meio
    $u.sobreSim.Content = $Sim; $u.sobreSim.IsEnabled = $true
    $u.sobreDigite.Text = ''
    $u.sobreDica.Visibility = 'Collapsed'
    $u.sobreSim.Style = $u.W.FindResource($(if ($Perigo) { 'BotaoPerigo' } else { 'Botao' }))
    $u.sobreCaixa.BorderBrush = $u.W.FindResource($(if ($Perigo) { 'Perigo' } else { 'Destaque' }))
    $u.sobre.Visibility = 'Visible'
    if ($Perigo) { [void]$u.sobreNao.Focus() }
}

function Show-Aviso([string]$Titulo, [string]$Numero, [string]$Texto) {
    Show-Pergunta '' $Titulo $Numero $Texto 'OK' '' $null
    $script:UI.sobreNao.Visibility = 'Collapsed'
}
