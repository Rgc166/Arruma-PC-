# =====================================================================
#  JANELA DE CONFIGURAÇÕES (⚙)  -  roda como usuário comum; salvar pede administrador
# =====================================================================
$script:AbasAjustes = [ordered]@{ geral = 'Geral'; area = 'Área de trabalho'; wall = 'Wallpaper'; pc = 'PC e usuários'; logs = 'Logs do sistema'; tecla = 'Atalho de teclado' }

function Get-XamlCampo([string]$Nome, [string]$Extra = '') {
    return "<Border Background=`"#060E22`" CornerRadius=`"9`" BorderBrush=`"{StaticResource Borda}`" BorderThickness=`"1`" $Extra><TextBox x:Name=`"$Nome`" Background=`"Transparent`" BorderThickness=`"0`" Foreground=`"White`" CaretBrush=`"White`" FontSize=`"13`" VerticalContentAlignment=`"Center`" Padding=`"8,0`"/></Border>"
}
function Get-XamlChave([string]$Nome, [string]$Titulo) {
    return "<CheckBox x:Name=`"$Nome`" Style=`"{StaticResource Chave}`" Margin=`"0,0,6,6`"><TextBlock Text=`"$Titulo`" FontSize=`"12.5`" TextWrapping=`"Wrap`"/></CheckBox>"
}

function Show-JanelaAjustes {
    Initialize-Nativo; Initialize-Pastas; Initialize-Ajustes
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $abas = ''; foreach ($a in $script:AbasAjustes.Keys) { $abas += "<RadioButton x:Name=`"aba_$a`" Style=`"{StaticResource Aba}`" GroupName=`"abas`" Content=`"$($script:AbasAjustes[$a])`"/>" }
    $tar = ''; foreach ($t in $script:NomesTarefas.Keys) { $tar += Get-XamlChave "auto_$t" $script:NomesTarefas[$t] }
    $tit = { param($t, $s) "<TextBlock Text=`"$t`" FontSize=`"15`" FontWeight=`"SemiBold`" Foreground=`"White`"/><TextBlock Text=`"$s`" FontSize=`"11.5`" Foreground=`"{StaticResource Suave}`" TextWrapping=`"Wrap`" Margin=`"0,1,0,8`"/>" }
    $xaml = @"
<Window $($script:XmlNs) Title="Configurações do Arruma PC" Width="1040" Height="690" MaxWidth="{x:Static SystemParameters.PrimaryScreenWidth}" MaxHeight="{x:Static SystemParameters.PrimaryScreenHeight}" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS-->
    <Style x:Key="Aba" TargetType="RadioButton"><Setter Property="Foreground" Value="#B4C3E2"/><Setter Property="FontSize" Value="13.5"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,0,5"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton"><Border x:Name="b" CornerRadius="10" Background="Transparent" Padding="14,9"><ContentPresenter/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#122145"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="b" Property="Background" Value="White"/><Setter Property="Foreground" Value="#0A1530"/><Setter Property="FontWeight" Value="SemiBold"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="Pilula" TargetType="RadioButton"><Setter Property="Foreground" Value="White"/><Setter Property="FontSize" Value="12"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,6,6"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton"><Border x:Name="b" CornerRadius="12" BorderThickness="1" BorderBrush="{StaticResource Borda}" Background="{StaticResource Cartao}" Padding="11,5"><ContentPresenter/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="b" Property="Background" Value="White"/><Setter Property="Foreground" Value="#0A1530"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="ItemSel" TargetType="ListBoxItem"><Setter Property="Foreground" Value="White"/><Setter Property="FontSize" Value="12.5"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border x:Name="b" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="8" Padding="10,6" Margin="0,0,0,4"><ContentPresenter/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsSelected" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="White"/><Setter TargetName="b" Property="Background" Value="#22376B"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="Celula" TargetType="Button"><Setter Property="Background" Value="#0E1B3D"/><Setter Property="Foreground" Value="White"/><Setter Property="FontSize" Value="10"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="3" Margin="1"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.7"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  </Window.Resources>
  <Border Background="{StaticResource Fundo}" CornerRadius="18" BorderBrush="{StaticResource Borda}" BorderThickness="1"><Grid>
   <Grid Margin="20,0,20,16">
    <Grid.RowDefinitions><RowDefinition Height="66"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid.ColumnDefinitions><ColumnDefinition Width="186"/><ColumnDefinition/></Grid.ColumnDefinitions>
    <Grid x:Name="cabecalho" Grid.ColumnSpan="2" Background="Transparent"><StackPanel VerticalAlignment="Center"><TextBlock Text="Configurações" FontSize="22" FontWeight="Bold" Foreground="White"/>
      <TextBlock x:Name="sub" FontSize="12.5" Foreground="{StaticResource Suave}"/></StackPanel><Button x:Name="fechar" Style="{StaticResource BotaoX}" ToolTip="Fechar (Esc)"/></Grid>
    <StackPanel Grid.Row="1" Margin="0,4,16,0">$abas</StackPanel>
    <Grid Grid.Row="1" Grid.Column="1" x:Name="paineis">

     <ScrollViewer x:Name="p_geral" VerticalScrollBarVisibility="Auto"><StackPanel Margin="0,0,12,0">
       $(& $tit 'Prazos' 'Quantos dias sem uso até sair.')
       <UniformGrid Columns="3" Margin="0,0,-8,10">
         <StackPanel Margin="0,0,8,0"><TextBlock Text="Documentos e Downloads" Foreground="#B4C3E2" FontSize="12" Margin="0,0,0,3"/>$(Get-XamlCampo 'dias' 'Height="34"')</StackPanel>
         <StackPanel Margin="0,0,8,0"><TextBlock Text="Projetos" Foreground="#B4C3E2" FontSize="12" Margin="0,0,0,3"/>$(Get-XamlCampo 'diasProj' 'Height="34"')</StackPanel>
         <StackPanel Margin="0,0,8,0"><TextBlock Text="Guardar logs" Foreground="#B4C3E2" FontSize="12" Margin="0,0,0,3"/>$(Get-XamlCampo 'diasLogs' 'Height="34"')</StackPanel></UniformGrid>
       <UniformGrid Columns="3" Margin="0,0,-6,6">$(Get-XamlChave 'lixeira' 'Usar a Lixeira (desligado = apaga de vez)')$(Get-XamlChave 'acesso' 'Considerar data de último acesso')$(Get-XamlChave 'autoAtualizar' 'Atualizar sozinho pelo GitHub (1x por dia)')</UniformGrid>
       $(& $tit 'O que o /auto faz' 'Tarefas executadas pelo Veyon.')
       <UniformGrid Columns="3" Margin="0,0,-6,6">$tar</UniformGrid>
       $(& $tit 'Nunca tocar' 'Um por linha: nome (Adobe) ou caminho. Aceita * no nome.')
       <Border Background="#060E22" CornerRadius="9" BorderBrush="{StaticResource Borda}" BorderThickness="1" Margin="0,0,0,10"><TextBox x:Name="exclusoes" Height="104" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" Background="Transparent" BorderThickness="0" Foreground="White" CaretBrush="White" FontSize="13" Padding="8,6"/></Border>
       $(& $tit 'Repositório do GitHub' 'No formato usuario/ArrumaPC. Vazio = sem atualização pelo GitHub.')
       $(Get-XamlCampo 'github' 'Height="34"')
     </StackPanel></ScrollViewer>

     <Grid x:Name="p_area"><Grid.ColumnDefinitions><ColumnDefinition Width="300"/><ColumnDefinition/></Grid.ColumnDefinitions>
       <Grid Margin="0,0,14,0"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
         <StackPanel>$(& $tit 'Atalhos' 'Os que o ArrumaPC cria e mantém, nesta ordem.')</StackPanel>
         <ListBox x:Name="listaAtalhos" Grid.Row="1" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemSel}" DisplayMemberPath="Rotulo" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
         <StackPanel Grid.Row="2"><UniformGrid Rows="1" Margin="-3,6,-3,6"><Button x:Name="subir" Margin="3,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="▲"/><Button x:Name="descer" Margin="3,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="▼"/><Button x:Name="remover" Margin="3,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="Remover"/></UniformGrid>
           <UniformGrid Rows="1" Margin="-3,0"><Button x:Name="addApp" Margin="3,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="+ App instalado"/><Button x:Name="addExe" Margin="3,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="+ Procurar .exe"/></UniformGrid></StackPanel></Grid>
       <Grid Grid.Column="1"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
         <StackPanel><WrapPanel><RadioButton x:Name="modo_padrao" Style="{StaticResource Pilula}" GroupName="modo" Content="Padrão"/><RadioButton x:Name="modo_simples" Style="{StaticResource Pilula}" GroupName="modo" Content="Simples"/><RadioButton x:Name="modo_livre" Style="{StaticResource Pilula}" GroupName="modo" Content="Livre"/></WrapPanel>
           <TextBlock x:Name="dicaModo" FontSize="11.5" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,0,0,8" MinHeight="32"/></StackPanel>
         <Border Grid.Row="1" Background="#060E22" CornerRadius="10" BorderBrush="{StaticResource Borda}" BorderThickness="1" Padding="6"><UniformGrid x:Name="grade"/></Border>
         <Button x:Name="usarAtuais" Grid.Row="2" Margin="0,8,0,0" Height="34" FontSize="12" Style="{StaticResource BotaoFraco}" Content="Usar as posições atuais dos ícones"/></Grid></Grid>

     <Grid x:Name="p_wall"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
       <StackPanel>$(& $tit 'Wallpaper' 'Imagem .jpg, .png ou .bmp. Ela é copiada para a pasta do app.')<WrapPanel><RadioButton x:Name="est_preencher" Style="{StaticResource Pilula}" GroupName="est" Content="Preencher" IsChecked="True"/><RadioButton x:Name="est_ajustar" Style="{StaticResource Pilula}" GroupName="est" Content="Ajustar"/><RadioButton x:Name="est_centralizar" Style="{StaticResource Pilula}" GroupName="est" Content="Centralizar"/><Button x:Name="escolherImg" Height="28" FontSize="12" Margin="10,0,0,6" Style="{StaticResource BotaoFraco}" Content="Escolher imagem…"/></WrapPanel></StackPanel>
       <Border Grid.Row="1" Background="#060E22" CornerRadius="10" BorderBrush="{StaticResource Borda}" BorderThickness="1" Margin="0,4,0,10"><Grid><TextBlock x:Name="semImg" Text="Nenhuma imagem escolhida" Foreground="#8296C2" HorizontalAlignment="Center" VerticalAlignment="Center"/><Image x:Name="previa" Margin="8" Stretch="Uniform"/></Grid></Border>
       <StackPanel Grid.Row="2"><UniformGrid Columns="3" Margin="0,0,-6,0">$(Get-XamlChave 'wFixar' 'Fixar para todos os usuários')$(Get-XamlChave 'wBloqueio' 'Também na tela de bloqueio')$(Get-XamlChave 'wReaplicar' 'Reaplicar no /auto')</UniformGrid>
         <TextBlock x:Name="avisoWall" FontSize="11.5" Foreground="#FFD28A" TextWrapping="Wrap" Margin="0,0,0,8"/></StackPanel>
       <UniformGrid Grid.Row="3" Rows="1" Margin="-4,0"><Button x:Name="wMim" Margin="4,0" Style="{StaticResource BotaoFraco}" Content="Aplicar só para mim"/><Button x:Name="wSoltar" Margin="4,0" Style="{StaticResource BotaoFraco}" Content="Soltar fixação"/><Button x:Name="wTodos" Margin="4,0" Style="{StaticResource Botao}" Content="Salvar no PC (admin)"/></UniformGrid></Grid>

     <StackPanel x:Name="p_pc">
       $(& $tit 'Nome do PC' 'Até 15 caracteres: letras, números e hífen. Só vale depois de reiniciar.')
       <Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>$(Get-XamlCampo 'nomePC' 'Height="38"')<Button x:Name="renomear" Grid.Column="1" Margin="8,0,0,0" Height="38" FontSize="13" Style="{StaticResource Botao}" Content="Renomear (admin)"/></Grid>
       <TextBlock x:Name="statusNome" FontSize="12" Foreground="{StaticResource Suave}" Margin="0,6,0,6"/>
       <WrapPanel x:Name="sugNomes"/>
       <Border Background="#33270F" BorderBrush="#8A6A2A" BorderThickness="1" CornerRadius="10" Padding="12,8" Margin="0,6,0,20"><TextBlock Text="⚠ Se o Veyon cadastra os PCs pelo nome, atualize a lista do Veyon depois de renomear, senão o PC some de lá." Foreground="#FFE3B0" FontSize="12" TextWrapping="Wrap"/></Border>
       $(& $tit 'Entrada automática (netplwiz)' "Restaura a caixa 'Os usuários devem digitar um nome de usuário e senha' e abre o netplwiz. O ArrumaPC não pede nem guarda senhas.")
       <Button x:Name="netplwiz" HorizontalAlignment="Left" Width="280" Style="{StaticResource BotaoFraco}" Content="Restaurar e abrir o netplwiz (admin)"/></StackPanel>

     <Grid x:Name="p_logs"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
       <StackPanel>$(& $tit 'Erros do Windows' 'Erros e falhas críticas de System e Application, agrupados por origem.')<WrapPanel><RadioButton x:Name="dias7" Style="{StaticResource Pilula}" GroupName="per" Content="7 dias" IsChecked="True"/><RadioButton x:Name="dias30" Style="{StaticResource Pilula}" GroupName="per" Content="30 dias"/><Button x:Name="lerLogs" Height="28" FontSize="12" Margin="8,0,0,6" Style="{StaticResource BotaoFraco}" Content="Ler de novo"/><Button x:Name="exportar" Height="28" FontSize="12" Margin="8,0,0,6" Style="{StaticResource BotaoFraco}" Content="Exportar .txt" IsEnabled="False"/></WrapPanel>
         <TextBlock x:Name="resumoLogs" FontSize="12" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,0,0,8"/></StackPanel>
       <ListBox x:Name="listaLogs" Grid.Row="1" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemLimpo}" ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.ScrollUnit="Pixel"><ListBox.ItemTemplate><DataTemplate>
         <Border Background="{StaticResource Cartao}" CornerRadius="9" Padding="11,7" Margin="0,0,0,4"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="54"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
           <TextBlock Text="{Binding Contagem}" FontSize="16" FontWeight="Bold" Foreground="{Binding Cor}" VerticalAlignment="Center"/>
           <StackPanel Grid.Column="1"><TextBlock Text="{Binding Titulo}" FontSize="12.5" FontWeight="SemiBold" Foreground="White" TextTrimming="CharacterEllipsis"/><TextBlock Text="{Binding Texto}" FontSize="11.5" Foreground="#B4C3E2" TextWrapping="Wrap"/></StackPanel>
           <TextBlock Grid.Column="2" Text="{Binding Quando}" FontSize="11" Foreground="#8296C2" Margin="8,0,0,0"/></Grid></Border></DataTemplate></ListBox.ItemTemplate></ListBox></Grid>

     <StackPanel x:Name="p_tecla">
       $(& $tit 'Atalho que abre o Arruma PC' 'Clique no campo e aperte a combinação.')
       <Border Background="#060E22" CornerRadius="12" BorderBrush="{StaticResource Borda}" BorderThickness="1" Height="62"><TextBox x:Name="captura" IsReadOnly="True" IsReadOnlyCaretVisible="False" Background="Transparent" BorderThickness="0" Foreground="White" FontSize="24" FontWeight="Bold" HorizontalContentAlignment="Center" VerticalContentAlignment="Center" Cursor="Hand"/></Border>
       <Border x:Name="statusTecla" CornerRadius="10" Padding="12,8" Margin="0,8,0,14" Background="#122145"><TextBlock x:Name="textoTecla" Foreground="White" FontSize="13" TextWrapping="Wrap" Text="Verificando os atalhos deste PC…"/></Border>
       $(& $tit 'Sugestões livres neste PC' 'Testadas agora no Windows, nos atalhos do PC e na lista dos programas do laboratório.')
       <WrapPanel x:Name="sugTeclas"/>
       <Button x:Name="testarTecla" HorizontalAlignment="Left" Width="220" Margin="0,10,0,0" Style="{StaticResource BotaoFraco}" Content="Testar"/>
       <TextBlock Text="Depois de salvar, talvez seja preciso sair da conta e entrar de novo. Alguns programas só são detectados pela lista 'atalhosConhecidos' do config.json." FontSize="11.5" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,12,0,0"/></StackPanel>
    </Grid>
    <Grid Grid.Row="2" Grid.ColumnSpan="2" Margin="0,12,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock x:Name="etapa" Foreground="{StaticResource Suave}" FontSize="12.5" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
      <Button x:Name="salvar" Grid.Column="1" MinWidth="230" Style="{StaticResource Botao}" Content="Salvar configurações"/></Grid>
   </Grid>
   <Border x:Name="escolha" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed"><Border Background="{StaticResource Fundo}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="16" Width="520" Margin="0,40" Padding="22,16"><Grid><Grid.RowDefinitions><RowDefinition Height="38"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
     <TextBlock Text="Escolher app" FontSize="18" FontWeight="Bold" Foreground="White"/>$(Get-XamlCampo 'buscaApp' 'Grid.Row="1" Height="36" Margin="0,0,0,8"')
     <ListBox x:Name="listaEscolha" Grid.Row="2" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemSel}" DisplayMemberPath="Nome" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
     <UniformGrid Grid.Row="3" Rows="1" Margin="-4,10,-4,0"><Button x:Name="escCancelar" Margin="4,0" Style="{StaticResource BotaoFraco}" Content="Cancelar"/><Button x:Name="escOk" Margin="4,0" Style="{StaticResource Botao}" Content="Adicionar"/></UniformGrid></Grid></Border></Border>
   $($script:XamlSobre)
  </Grid></Border>
</Window>
"@
    $w = New-Janela $xaml
    $u = @{ W = $w; Cfg = $cfg; Trab = $null; Confirmando = ''; Lnks = $null; Apps = $null; Tecla = $cfg.TeclaDeAtalho; Imagem = ''; Eventos = $null; Aba = ''
            Atalhos = (New-Object Collections.ObjectModel.ObservableCollection[object]); Pos = @{}; Cols = 20; Lins = 9; Icones = @(); Testando = $false; Fila = (New-Object Collections.ArrayList) }
    $nomes = @('cabecalho', 'fechar', 'sub', 'paineis', 'dias', 'diasProj', 'diasLogs', 'lixeira', 'acesso', 'autoAtualizar', 'exclusoes', 'github', 'listaAtalhos', 'subir', 'descer', 'remover', 'addApp', 'addExe', 'modo_padrao', 'modo_simples', 'modo_livre', 'dicaModo', 'grade', 'usarAtuais',
        'est_preencher', 'est_ajustar', 'est_centralizar', 'escolherImg', 'semImg', 'previa', 'wFixar', 'wBloqueio', 'wReaplicar', 'avisoWall', 'wMim', 'wSoltar', 'wTodos', 'nomePC', 'renomear', 'statusNome', 'sugNomes', 'netplwiz',
        'dias7', 'dias30', 'lerLogs', 'exportar', 'resumoLogs', 'listaLogs', 'captura', 'statusTecla', 'textoTecla', 'sugTeclas', 'testarTecla', 'etapa', 'salvar', 'escolha', 'buscaApp', 'listaEscolha', 'escCancelar', 'escOk')
    foreach ($a in $script:AbasAjustes.Keys) { $nomes += "aba_$a"; $nomes += "p_$a" }
    foreach ($n in $nomes + $script:NomesSobre) { $u[$n] = $w.FindName($n) }
    $script:UI = $u
    $u.Ocupado = { $false }       # nada aqui continua em segundo plano: fechar fecha
    Initialize-Bandeja; Initialize-Sobre
    $u.sub.Text = $(if (Test-Instalado) { 'Valem só neste PC e continuam depois de atualizar. Salvar pede administrador.' } else { 'O ArrumaPC não está instalado aqui: salvo ao lado do programa.' })
    foreach ($a in $script:AbasAjustes.Keys) { $u["aba_$a"].Add_Checked({ param($s, $e) Show-AbaAjustes ($s.Name -replace '^aba_', '') }) }

    # --- valores atuais
    $u.dias.Text = "$($cfg.Dias)"; $u.diasProj.Text = "$($cfg.DiasProjetos)"; $u.diasLogs.Text = "$($cfg.DiasLogs)"
    $u.lixeira.IsChecked = $cfg.UsarLixeira; $u.acesso.IsChecked = [ArrumaPC.Entrada]::UsarAcesso; $u.autoAtualizar.IsChecked = $cfg.AtualizacaoAuto
    foreach ($t in $script:NomesTarefas.Keys) { $w.FindName("auto_$t").IsChecked = [bool]$cfg.TarefasAuto[$t] }
    $u.exclusoes.Text = (@($cfg.Exclusoes) -join "`r`n"); $u.github.Text = $cfg.GitHub
    foreach ($a in $cfg.Atalhos) { $u.Atalhos.Add((New-ItemAtalho ([string]$a.nome) @(Get-Valor $a 'caminhos' @()) ([string](Get-Valor $a 'appId' '')))) }
    foreach ($p in $cfg.Posicoes) { $u.Pos[[string]$p.nome] = @([int]$p.col, [int]$p.lin) }
    $u.listaAtalhos.ItemsSource = $u.Atalhos
    $u["modo_$($cfg.Modo)"].IsChecked = $true
    if ($cfg.Wallpaper) {
        $u["est_$($cfg.Wallpaper.estilo)"].IsChecked = $true
        $u.wFixar.IsChecked = [bool]$cfg.Wallpaper.fixar; $u.wBloqueio.IsChecked = [bool]$cfg.Wallpaper.bloqueio; $u.wReaplicar.IsChecked = [bool]$cfg.Wallpaper.reaplicar
        $x = Join-Path (Get-PastaWall) ([string]$cfg.Wallpaper.arquivo); if ([IO.File]::Exists($x)) { Set-PreviaWall $x }
    }
    try { $ed = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID; if ($ed -notmatch 'Enterprise|Education|IoT') { $u.avisoWall.Text = "Este Windows é $ed. A Microsoft só garante a fixação no Enterprise, LTSC e Education; aqui ela pode não pegar." } } catch { }
    $u.nomePC.Text = $env:COMPUTERNAME
    foreach ($n in 'LAB-PC01', 'LABA-PC01', 'LABB-PC01', 'PROF-LAB') { $b = New-BotaoPilula $n; $b.Add_Click({ param($s, $e) $script:UI.nomePC.Text = [string]$s.Content }); [void]$u.sugNomes.Children.Add($b) }
    try { $g = [ArrumaPC.AreaTrabalho]::Grade(); $u.Cols = $g[0]; $u.Lins = $g[1] } catch { $u.etapa.Text = 'Não consegui ler a grade da área de trabalho; usando uma aproximada.' }

    # --- eventos
    $u.cabecalho.Add_MouseLeftButtonDown({ try { $script:UI.W.DragMove() } catch { } })
    $u.fechar.Add_Click({ Request-Fechar })
    $u.salvar.Add_Click({ Save-Ajustes })
    foreach ($m in $script:ModosArea) { $u["modo_$m"].Add_Checked({ Update-GradeAjustes }) }
    $u.listaAtalhos.Add_SelectionChanged({ Update-GradeAjustes })
    $u.subir.Add_Click({ Move-ItemAtalho -1 }); $u.descer.Add_Click({ Move-ItemAtalho 1 })
    $u.remover.Add_Click({ $i = $script:UI.listaAtalhos.SelectedIndex; if ($i -ge 0) { $script:UI.Pos.Remove([string]$script:UI.Atalhos[$i].Nome); $script:UI.Atalhos.RemoveAt($i); Update-GradeAjustes } })
    $u.addExe.Add_Click({
            $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Title = 'Escolha o programa'; $d.Filter = 'Programas (*.exe)|*.exe'
            if ($d.ShowDialog($script:UI.W)) { Add-ItemAtalho ([IO.Path]::GetFileNameWithoutExtension($d.FileName)) @(ConvertTo-CaminhoPortatil $d.FileName) '' }
        })
    $u.addApp.Add_Click({ $script:UI.escolha.Visibility = 'Visible'; $script:UI.buscaApp.Text = ''; if ($null -eq $script:UI.Apps) { $script:UI.listaEscolha.ItemsSource = @([pscustomobject]@{ Nome = 'Lendo os apps…' }); Start-Ajuste 'atalhos-listar' $null } else { Update-EscolhaApps } })
    $u.buscaApp.Add_TextChanged({ Update-EscolhaApps })
    $u.escCancelar.Add_Click({ $script:UI.escolha.Visibility = 'Collapsed' })
    $u.escOk.Add_Click({
            $x = $script:UI.listaEscolha.SelectedItem
            if (-not $x -or $null -eq $script:UI.Apps) { return }
            $script:UI.escolha.Visibility = 'Collapsed'
            if ($x.AppId) { Add-ItemAtalho $x.Nome @() $x.AppId } else { Add-ItemAtalho $x.Nome @(ConvertTo-CaminhoPortatil $x.Exe) '' }
        })
    $u.usarAtuais.Add_Click({ Read-PosicoesAtuais })
    $u.escolherImg.Add_Click({
            $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Title = 'Escolha a imagem'; $d.Filter = 'Imagens|*.jpg;*.jpeg;*.png;*.bmp'
            if ($d.ShowDialog($script:UI.W)) { Set-PreviaWall $d.FileName }
        })
    $u.wMim.Add_Click({
            $u = $script:UI
            if (-not $u.Imagem) { $u.etapa.Text = 'Escolha uma imagem primeiro.'; return }
            try {
                $p = Join-Path $script:Pastas.Local 'ArrumaPC\wallpapers'
                Set-WallpaperUsuario (Join-Path $p (Convert-Wallpaper $u.Imagem $p)) (Get-EstiloWall)
                $u.etapa.Text = 'Wallpaper aplicado para este usuário.'
            } catch { Show-Aviso 'Não deu para aplicar' '' $_.Exception.Message }
        })
    $u.wTodos.Add_Click({
            $u = $script:UI
            if (-not $u.Imagem) { $u.etapa.Text = 'Escolha uma imagem primeiro.'; return }
            Start-PedidoAjustes @{ acao = 'wallpaper'; imagem = $u.Imagem; estilo = (Get-EstiloWall); fixar = [bool]$u.wFixar.IsChecked; bloqueio = [bool]$u.wBloqueio.IsChecked; reaplicar = [bool]$u.wReaplicar.IsChecked } 'Salvando o wallpaper…'
        })
    $u.wSoltar.Add_Click({ Start-PedidoAjustes @{ acao = 'soltar-wallpaper' } 'Soltando a fixação…' })
    $u.nomePC.Add_TextChanged({ Update-NomePC })
    $u.renomear.Add_Click({ Start-PedidoAjustes @{ acao = 'renomear'; nome = $script:UI.nomePC.Text.Trim() } 'Renomeando…' })
    $u.netplwiz.Add_Click({ Start-PedidoAjustes @{ acao = 'netplwiz' } 'Abrindo o netplwiz…' })
    foreach ($r in 'dias7', 'dias30') { $u[$r].Add_Checked({ Start-LeituraLogs }) }
    $u.lerLogs.Add_Click({ Start-LeituraLogs })
    $u.exportar.Add_Click({
            $d = New-Object Microsoft.Win32.SaveFileDialog; $d.Title = 'Salvar relatório'; $d.Filter = 'Texto (*.txt)|*.txt'; $d.FileName = "ArrumaPC-logs_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyy-MM-dd').txt"; $d.InitialDirectory = $script:Pastas.Documentos
            if ($d.ShowDialog($script:UI.W)) { try { [IO.File]::WriteAllText($d.FileName, (Get-TextoEventos $script:UI.Eventos), (New-Object Text.UTF8Encoding($true))); $script:UI.etapa.Text = "Relatório salvo: $($d.FileName)" } catch { Show-Aviso 'Não deu para salvar' '' $_.Exception.Message } }
        })
    $u.captura.Add_PreviewKeyDown({ param($s, $e) Read-Combinacao $e })
    $u.testarTecla.Add_Click({ Start-TesteTecla })
    $w.Add_Closed({ [ArrumaPC.TeclaGlobal]::Parar() })

    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(120)
    $rel.Add_Tick({ try { Update-JanelaAjustes } catch { $script:UI.etapa.Text = $_.Exception.Message } })
    $rel.Start()
    $u.captura.Text = $u.Tecla
    Update-NomePC
    $u.aba_geral.IsChecked = $true
    Update-BotoesAjustes
    Invoke-Janela $w
    $rel.Stop()
}

function New-BotaoPilula([string]$Texto) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $script:UI.W.FindResource('BotaoFraco'); $b.Content = $Texto; $b.Height = 32; $b.FontSize = 12
    $b.Margin = New-Object Windows.Thickness 0, 0, 6, 6
    return $b
}
function Show-AbaAjustes([string]$Aba) {
    $u = $script:UI
    $u.Aba = $Aba
    foreach ($a in $script:AbasAjustes.Keys) { $u["p_$a"].Visibility = $(if ($a -eq $Aba) { 'Visible' } else { 'Collapsed' }) }
    $u.salvar.Visibility = $(if ($Aba -in 'geral', 'area', 'tecla') { 'Visible' } else { 'Collapsed' })
    switch ($Aba) {
        'area'  { Update-GradeAjustes }
        'logs'  { if ($null -eq $u.Eventos) { Start-LeituraLogs } }
        'tecla' { if ($null -eq $u.Lnks) { Start-Ajuste 'teclas-lnk' $null } else { Update-StatusTecla } }
    }
}

# ---------- trabalho em segundo plano (um por vez, com fila) ----------
function Start-Ajuste([string]$Etapa, $Dados) {
    $u = $script:UI
    if ($u.Trab) { if ($u.Trab.Etapa -ne $Etapa) { [void]$u.Fila.Add(@($Etapa, $Dados)) }; return }
    $u.Trab = Start-Trabalho $Etapa $Dados $null
    Update-BotoesAjustes
}
function Start-PedidoAjustes($Pedido, [string]$Texto) {
    $u = $script:UI
    if ($u.Trab) { $u.etapa.Text = 'Espere terminar o que está em andamento.'; return }
    $u.etapa.Text = $Texto
    Start-Ajuste 'ajustes-admin' (([pscustomobject]$Pedido) | ConvertTo-Json -Depth 8 -Compress)
}
function Update-BotoesAjustes {
    $u = $script:UI; $l = -not $u.Trab
    foreach ($n in 'salvar', 'wTodos', 'wSoltar', 'wMim', 'netplwiz', 'lerLogs') { $u[$n].IsEnabled = $l }
    $u.renomear.IsEnabled = $l -and -not (Test-NomePC $u.nomePC.Text.Trim())
    $u.exportar.IsEnabled = [bool]$u.Eventos
}
function Update-JanelaAjustes {
    $u = $script:UI
    if ($u.Testando) {
        switch ([ArrumaPC.TeclaGlobal]::Estado) {
            2 { $u.Testando = $false; $u.testarTecla.Content = 'Testar'; Show-Aviso 'Funcionou!' $u.Tecla 'A combinação foi recebida.' }
            3 { $u.Testando = $false; $u.testarTecla.Content = 'Testar'; $u.etapa.Text = 'Tempo esgotado: a combinação não foi apertada.' }
            4 { $u.Testando = $false; $u.testarTecla.Content = 'Testar'; $u.etapa.Text = 'Não deu para testar: a combinação já está em uso.' }
        }
    }
    if (-not $u.Trab) {
        if ($u.Fila.Count) { $p = $u.Fila[0]; $u.Fila.RemoveAt(0); Start-Ajuste $p[0] $p[1] }
        return
    }
    Read-Trabalho $u.Trab { param($m) }
    if (-not $u.Trab.Fim) { return }
    $f = $u.Trab.Fim
    Close-Trabalho $u.Trab; $u.Trab = $null
    if (-not $f.Ok) {
        $u.etapa.Text = $f.Erro
        if ($f.Etapa -eq 'teclas-lnk') { $u.Lnks = @{}; Update-StatusTecla }
        if ($f.Etapa -eq 'eventos') { $u.resumoLogs.Text = $f.Erro }
        if ($f.Etapa -eq 'ajustes-admin') { Show-Aviso 'Não foi salvo' '' $f.Erro }
    } else {
        switch ($f.Etapa) {
            'teclas-lnk'     { $u.Lnks = $f.Dados; Update-StatusTecla; Update-SugestoesTecla }
            'atalhos-listar' { $u.Apps = @($f.Dados); Update-EscolhaApps }
            'eventos'        { $u.Eventos = $f.Dados; Update-ListaLogs }
            'ajustes-admin'  { $u.etapa.Text = [string]$f.Dados; $u.Lnks = $null; if ($u.Aba -eq 'tecla') { [void]$u.Fila.Add(@('teclas-lnk', $null)) }; Show-Aviso 'Pronto' '' ([string]$f.Dados) }
        }
    }
    Update-BotoesAjustes
}

# ---------- salvar ----------
function Save-Ajustes {
    $u = $script:UI
    try {
        $loc = Get-AjustesDaTela
        Test-ConfigLocal $loc
        # Combinação vermelha não é salva; amarela só avisa
        if ($u.Tecla -ne $u.Cfg.TeclaDeAtalho) {
            $lk = $u.Lnks; if ($null -eq $lk) { $lk = Get-TeclasLnk }
            $r = Test-Tecla $u.Tecla $lk $u.Cfg.AtalhosConhecidos
            if ($r.Cor -eq 'vermelho') { throw "Atalho $($u.Tecla): $($r.Texto)" }
        }
    } catch { Show-Aviso 'Confira antes de salvar' '' $_.Exception.Message; return }
    Start-PedidoAjustes @{ acao = 'salvar'; local = $loc } 'Salvando…'
}
function Get-AjustesDaTela {
    # Só o que for diferente do config.json
    $u = $script:UI
    $num = { param($t, $n) $v = 0; if (-not [int]::TryParse($t.Trim(), [ref]$v)) { throw "'$n' precisa ser um número." }; $v }
    $base = [IO.File]::ReadAllText((Join-Path $script:PastaScript 'config.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
    $novo = [ordered]@{
        diasInatividade = (& $num $u.dias.Text 'Documentos e Downloads'); diasProjetos = (& $num $u.diasProj.Text 'Projetos'); diasRetencaoLogs = (& $num $u.diasLogs.Text 'Guardar logs')
        usarLixeira = [bool]$u.lixeira.IsChecked; considerarUltimoAcesso = [bool]$u.acesso.IsChecked; atualizacaoAutomatica = [bool]$u.autoAtualizar.IsChecked
        exclusoes = [string[]]@($u.exclusoes.Text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        github = $u.github.Text.Trim(); teclaDeAtalho = $u.Tecla
    }
    $padrao = @{ diasInatividade = 90; diasProjetos = 120; diasRetencaoLogs = 30; usarLixeira = $true; considerarUltimoAcesso = $true; atualizacaoAutomatica = $true; exclusoes = @(); github = ''; teclaDeAtalho = 'Ctrl+Alt+F6' }
    $loc = New-Object psobject
    foreach ($k in $novo.Keys) {
        $b = Get-Valor $base $k $padrao[$k]
        if ((ConvertTo-Json @($novo[$k]) -Compress) -cne (ConvertTo-Json @($b) -Compress)) { $loc | Add-Member -NotePropertyName $k -NotePropertyValue $novo[$k] }
    }
    $t = New-Object psobject; $bt = Get-Valor $base 'tarefasAuto' $null
    foreach ($k in $script:NomesTarefas.Keys) { $v = [bool]$u.W.FindName("auto_$k").IsChecked; if ((Get-Valor $bt $k $null) -ne $v) { $t | Add-Member -NotePropertyName $k -NotePropertyValue $v } }
    if (@($t.PSObject.Properties).Count) { $loc | Add-Member -NotePropertyName tarefasAuto -NotePropertyValue $t }
    $a = New-Object psobject; $ba = Get-Valor $base 'areaDeTrabalho' $null
    $modo = Get-ModoTela
    if ($modo -ne (Get-Valor $ba 'modo' 'padrao')) { $a | Add-Member -NotePropertyName modo -NotePropertyValue $modo }
    $at = @(foreach ($x in $u.Atalhos) { if ($x.AppId) { [pscustomobject]@{ nome = $x.Nome; appId = $x.AppId } } else { [pscustomobject]@{ nome = $x.Nome; caminhos = [string[]]$x.Caminhos } } })
    if ((ConvertTo-Json $at -Depth 5 -Compress) -cne (ConvertTo-Json @(Get-Valor $ba 'atalhos' @()) -Depth 5 -Compress)) { $a | Add-Member -NotePropertyName atalhos -NotePropertyValue ([object[]]$at) }
    $ps = @(foreach ($n in @('Lixeira') + @($u.Atalhos | ForEach-Object { $_.Nome })) { if ($u.Pos.ContainsKey($n)) { [pscustomobject]@{ nome = $n; col = $u.Pos[$n][0]; lin = $u.Pos[$n][1] } } })
    if ($ps.Count) { $a | Add-Member -NotePropertyName posicoes -NotePropertyValue ([object[]]$ps) }
    if (@($a.PSObject.Properties).Count) { $loc | Add-Member -NotePropertyName areaDeTrabalho -NotePropertyValue $a }
    return $loc
}

# ---------- área de trabalho ----------
function New-ItemAtalho([string]$Nome, $Caminhos, [string]$AppId) {
    $ok = [bool]$AppId
    foreach ($c in @($Caminhos)) { $x = [Environment]::ExpandEnvironmentVariables([string]$c); if ([IO.File]::Exists($x)) { $ok = $true } }
    return [pscustomobject]@{ Nome = $Nome; Caminhos = [string[]]@($Caminhos); AppId = $AppId; Rotulo = "$Nome$(if (-not $ok) { '  (não instalado aqui)' })" }
}
function Add-ItemAtalho([string]$Nome, $Caminhos, [string]$AppId) {
    $u = $script:UI
    foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $Nome = $Nome.Replace([string]$c, '') }
    if (@($u.Atalhos | Where-Object { $_.Nome -ieq $Nome }).Count) { $u.etapa.Text = "'$Nome' já está na lista."; return }
    $u.Atalhos.Add((New-ItemAtalho $Nome $Caminhos $AppId))
    $u.listaAtalhos.SelectedIndex = $u.Atalhos.Count - 1
    Update-GradeAjustes
}
function Move-ItemAtalho([int]$Passo) {
    $u = $script:UI; $i = $u.listaAtalhos.SelectedIndex; $j = $i + $Passo
    if ($i -lt 0 -or $j -lt 0 -or $j -ge $u.Atalhos.Count) { return }
    $u.Atalhos.Move($i, $j); $u.listaAtalhos.SelectedIndex = $j; Update-GradeAjustes
}
function Update-EscolhaApps {
    $u = $script:UI
    if ($null -eq $u.Apps) { return }
    $f = $u.buscaApp.Text.Trim()
    $u.listaEscolha.ItemsSource = @($u.Apps | Where-Object { -not $f -or $_.Nome.IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0 })
}
function Get-ModoTela { foreach ($m in $script:ModosArea) { if ($script:UI["modo_$m"].IsChecked) { return $m } }; return 'padrao' }
function Get-CelulasTela {
    # "col,lin" -> nome, do jeito que a tarefa vai posicionar
    $u = $script:UI; $r = @{}
    $nomes = @(); if ($u.Cfg.MostrarLixeira) { $nomes += 'Lixeira' }; $nomes += @($u.Atalhos | ForEach-Object { $_.Nome })
    $livre = (Get-ModoTela) -eq 'livre'
    if ($livre) { foreach ($n in $nomes) { if ($u.Pos.ContainsKey($n)) { $c = [math]::Min($u.Pos[$n][0], $u.Cols - 1); $l = [math]::Min($u.Pos[$n][1], $u.Lins - 1); if (-not $r.ContainsKey("$c,$l")) { $r["$c,$l"] = $n } } } }
    $i = 0
    foreach ($n in $nomes) {
        if ($r.ContainsValue($n)) { continue }
        while ($r.ContainsKey("$([math]::Floor($i / $u.Lins)),$($i % $u.Lins)")) { $i++ }
        $r["$([math]::Floor($i / $u.Lins)),$($i % $u.Lins)"] = $n; $i++
    }
    return $r
}
function Update-GradeAjustes {
    $u = $script:UI
    if ($u.Aba -ne 'area') { return }
    $modo = Get-ModoTela
    $u.dicaModo.Text = @{ padrao = 'Atalhos à esquerda; projetos em uso ficam no canto escolhido no config.'; simples = 'Atalhos em ordem com "Organizar automaticamente" ligado. Os projetos em uso ficam logo depois deles.'; livre = 'Escolha um atalho na lista (nenhum = Lixeira) e clique na célula. O resto vai para o lado direito.' }[$modo]
    $u.usarAtuais.IsEnabled = $modo -eq 'livre'
    $u.grade.Columns = $u.Cols; $u.grade.Rows = $u.Lins
    $cel = Get-CelulasTela
    $sel = $u.listaAtalhos.SelectedItem; $ns = $(if ($sel) { $sel.Nome } else { 'Lixeira' })
    $u.grade.Children.Clear()
    for ($l = 0; $l -lt $u.Lins; $l++) {
        for ($c = 0; $c -lt $u.Cols; $c++) {
            $b = New-Object Windows.Controls.Button
            $b.Style = $u.W.FindResource('Celula'); $b.Tag = "$c,$l"
            $n = $cel["$c,$l"]
            if ($n) {
                $b.Content = $(if ($n -eq 'Lixeira') { '🗑' } else { $n.Substring(0, [math]::Min(2, $n.Length)) }); $b.ToolTip = $n
                $b.Background = $(if ($modo -eq 'livre' -and $n -eq $ns) { '#E5A93C' } else { '#3F62B5' })
            }
            if ($modo -eq 'livre') { $b.Cursor = 'Hand'; $b.Add_Click({ param($s, $e) Set-CelulaAtalho ([string]$s.Tag) }) }
            [void]$u.grade.Children.Add($b)
        }
    }
}
function Set-CelulaAtalho([string]$Cel) {
    $u = $script:UI; $c, $l = $Cel -split ','
    $sel = $u.listaAtalhos.SelectedItem; $n = $(if ($sel) { $sel.Nome } else { 'Lixeira' })
    $antes = (Get-CelulasTela)
    # Fixa todos onde estão na prévia, para mover só o escolhido; se a célula tem dono, trocam de lugar
    foreach ($k in $antes.Keys) { $x, $y = $k -split ','; $u.Pos[$antes[$k]] = @([int]$x, [int]$y) }
    $dono = $antes[$Cel]
    if ($dono -and $dono -ne $n) { $u.Pos[$dono] = $u.Pos[$n] }
    $u.Pos[$n] = @([int]$c, [int]$l)
    Update-GradeAjustes
}
function Read-PosicoesAtuais {
    $u = $script:UI
    try { $ic = @([ArrumaPC.AreaTrabalho]::Celulas()) } catch { Show-Aviso 'Não consegui ler os ícones' '' $_.Exception.Message; return }
    $n = 0
    foreach ($i in $ic) {
        $nome = $(if ($i.Nome -ieq '::{645FF040-5081-101B-9F08-00AA002F954E}') { 'Lixeira' } else { [IO.Path]::GetFileNameWithoutExtension($i.Nome) })
        if ($nome -ne 'Lixeira') { $x = @($u.Atalhos | Where-Object { $_.Nome -ieq $nome }); if (-not $x.Count -or $i.Nome -notlike '*.lnk') { continue }; $nome = $x[0].Nome }
        $u.Pos[$nome] = @([math]::Max(0, $i.X), [math]::Max(0, $i.Y)); $n++
    }
    $u.etapa.Text = "$n posição(ões) lidas da área de trabalho. Falta salvar."
    Update-GradeAjustes
}

# ---------- wallpaper, PC, logs ----------
function Get-EstiloWall { foreach ($e in $script:EstilosWall) { if ($script:UI["est_$e"].IsChecked) { return $e } }; return 'preencher' }
function Set-PreviaWall([string]$Arquivo) {
    $u = $script:UI
    try {
        $b = New-Object Windows.Media.Imaging.BitmapImage
        $b.BeginInit(); $b.CacheOption = 'OnLoad'; $b.DecodePixelWidth = 900; $b.UriSource = New-Object Uri $Arquivo; $b.EndInit()
        $u.previa.Source = $b; $u.semImg.Visibility = 'Collapsed'; $u.Imagem = $Arquivo
    } catch { Show-Aviso 'Imagem inválida' '' 'Não consegui abrir esta imagem.' }
}
function Update-NomePC {
    $u = $script:UI; $m = Test-NomePC $u.nomePC.Text.Trim()
    $u.statusNome.Text = $(if ($m) { $m } else { "Nome válido. Hoje o PC se chama $env:COMPUTERNAME." })
    Update-BotoesAjustes
}
function Start-LeituraLogs {
    $u = $script:UI
    if ($u.Aba -ne 'logs') { return }
    $u.resumoLogs.Text = 'Lendo os logs…'
    Start-Ajuste 'eventos' $(if ($u.dias30.IsChecked) { 30 } else { 7 })
}
function Update-ListaLogs {
    $u = $script:UI; $r = $u.Eventos; $tot = 0
    $l = @(foreach ($i in $r.Itens) {
            $tot += $i.Quantos
            [pscustomobject]@{ Contagem = "$($i.Quantos)×"; Cor = $(if ($i.Critico) { '#FF8A9B' } elseif ($i.Conhecido) { '#FFD28A' } else { '#B4C3E2' }); Titulo = "$($i.Origem)  •  evento $($i.Id)"; Texto = $i.Texto; Quando = $i.Ultimo.ToString('dd/MM HH:mm') }
        })
    $u.listaLogs.ItemsSource = $l
    $u.resumoLogs.Text = "$tot evento(s) de $($l.Count) tipo(s) nos últimos $($r.Dias) dias. $($r.Dump)$(if ($r.Cheio) { ' Só os mais recentes foram contados.' })$(if (@($r.Falhas).Count) { " Não consegui ler: $($r.Falhas -join '; ')" })"
}

# ---------- atalho de teclado ----------
function Read-Combinacao($E) {
    $u = $script:UI
    $k = $E.Key; if ($k -eq 'System') { $k = $E.SystemKey }
    if ("$k" -in 'Escape', 'Tab') { return }
    $E.Handled = $true
    if ("$k" -match 'Ctrl|Alt|Shift|^LWin$|^RWin$') { return }
    $m = [Windows.Input.Keyboard]::Modifiers; $n = @()
    if ($m -band [Windows.Input.ModifierKeys]::Control) { $n += 'Ctrl' }; if ($m -band [Windows.Input.ModifierKeys]::Alt) { $n += 'Alt' }; if ($m -band [Windows.Input.ModifierKeys]::Shift) { $n += 'Shift' }
    if ($m -band [Windows.Input.ModifierKeys]::Windows) { $n += 'Win' }
    $t = "$k" -replace '^D(\d)$', '$1' -replace '^NumPad(\d)$', '$1'
    Set-TeclaTela (($n + $t) -join '+')
}
function Set-TeclaTela([string]$Texto) {
    $u = $script:UI
    try { $Texto = (ConvertTo-Tecla $Texto).Texto } catch { }
    $u.Tecla = $Texto; $u.captura.Text = $Texto
    Update-StatusTecla
}
function Update-StatusTecla {
    $u = $script:UI
    if ($null -eq $u.Lnks) { return }
    $r = Test-Tecla $u.Tecla $u.Lnks $u.Cfg.AtalhosConhecidos
    $u.statusTecla.Background = @{ verde = '#14432F'; amarelo = '#4A3A10'; vermelho = '#4F1A2A'; atual = '#122145' }[$r.Cor]
    $u.textoTecla.Text = @{ verde = '● '; amarelo = '● '; vermelho = '● '; atual = '✔ ' }[$r.Cor] + $r.Texto
    $u.testarTecla.IsEnabled = $r.Cor -in 'verde', 'amarelo'
}
function Update-SugestoesTecla {
    $u = $script:UI
    $u.sugTeclas.Children.Clear()
    foreach ($t in @(Get-SugestoesTecla $u.Lnks $u.Cfg.AtalhosConhecidos)) { $b = New-BotaoPilula $t; $b.Add_Click({ param($s, $e) Set-TeclaTela ([string]$s.Content) }); [void]$u.sugTeclas.Children.Add($b) }
}
function Start-TesteTecla {
    $u = $script:UI
    if ($u.Testando) { [ArrumaPC.TeclaGlobal]::Parar(); $u.Testando = $false; $u.testarTecla.Content = 'Testar'; return }
    try { $k = ConvertTo-Tecla $u.Tecla } catch { $u.etapa.Text = $_.Exception.Message; return }
    $u.Testando = $true; $u.testarTecla.Content = 'Aperte agora… (10 s)'
    [ArrumaPC.TeclaGlobal]::Esperar($k.Mods, $k.Vk, 10000)
}
