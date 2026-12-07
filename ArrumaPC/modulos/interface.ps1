# =====================================================================
#  INTERFACE (WPF) - azul-escuro com branco
# =====================================================================
$script:XamlEstilos = @'
    <SolidColorBrush x:Key="Fundo" Color="#0A1530"/>
    <SolidColorBrush x:Key="Cartao" Color="#122145"/>
    <SolidColorBrush x:Key="Borda" Color="#2B3F70"/>
    <SolidColorBrush x:Key="Destaque" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="Texto" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="Suave" Color="#B4C3E2"/>
    <SolidColorBrush x:Key="Perigo" Color="#E5566F"/>
    <Style x:Key="Botao" TargetType="Button">
      <Setter Property="Foreground" Value="{StaticResource Fundo}"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="14"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Background" Value="{StaticResource Destaque}"/><Setter Property="BorderBrush" Value="{StaticResource Destaque}"/><Setter Property="Height" Value="40"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="10" BorderThickness="1" BorderBrush="{TemplateBinding BorderBrush}" Padding="12,0">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.82"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="BotaoFraco" TargetType="Button" BasedOn="{StaticResource Botao}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="{StaticResource Destaque}"/>
    </Style>
    <Style x:Key="BotaoPerigo" TargetType="Button" BasedOn="{StaticResource Botao}">
      <Setter Property="Background" Value="#B8324C"/><Setter Property="BorderBrush" Value="#E5566F"/><Setter Property="Foreground" Value="White"/>
    </Style>
    <Style x:Key="BotaoX" TargetType="Button"><Setter Property="HorizontalAlignment" Value="Right"/><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="Width" Value="34"/><Setter Property="Height" Value="34"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#B4C3E2"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="17" Background="Transparent"><TextBlock Text="✕" FontSize="14" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/><Setter Property="Foreground" Value="{StaticResource Destaque}"/>
      <Setter Property="Background" Value="#1C2E5A"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ProgressBar">
        <Grid><Border x:Name="PART_Track" CornerRadius="4" Background="{TemplateBinding Background}"/>
          <Border x:Name="PART_Indicator" CornerRadius="4" HorizontalAlignment="Left" Background="{TemplateBinding Foreground}"/>
          <Border x:Name="Ind" CornerRadius="4" Background="{TemplateBinding Foreground}" Visibility="Collapsed" Opacity="0.4"/></Grid>
        <ControlTemplate.Triggers><Trigger Property="IsIndeterminate" Value="True">
          <Setter TargetName="Ind" Property="Visibility" Value="Visible"/><Setter TargetName="PART_Indicator" Property="Visibility" Value="Collapsed"/>
          <Trigger.EnterActions><BeginStoryboard x:Name="sb"><Storyboard RepeatBehavior="Forever" AutoReverse="True">
            <DoubleAnimation Storyboard.TargetName="Ind" Storyboard.TargetProperty="Opacity" From="0.15" To="0.8" Duration="0:0:0.8"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><StopStoryboard BeginStoryboardName="sb"/></Trigger.ExitActions>
        </Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar"><Setter Property="Width" Value="8"/><Setter Property="MinWidth" Value="8"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Track x:Name="PART_Track" IsDirectionReversed="True">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#4A64A3"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter>
      <Style.Triggers><Trigger Property="Orientation" Value="Horizontal"><Setter Property="Width" Value="Auto"/><Setter Property="Height" Value="8"/><Setter Property="MinHeight" Value="8"/>
        <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Track x:Name="PART_Track"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#4A64A3"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter></Trigger></Style.Triggers></Style>
    <Style TargetType="ToolTip"><Setter Property="Background" Value="#122145"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#2B3F70"/><Setter Property="FontSize" Value="12"/></Style>
    <Style x:Key="MarcaLista" TargetType="CheckBox"><Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="q" Width="18" Height="18" CornerRadius="5" Background="#060E22" BorderBrush="#4A64A3" BorderThickness="1.5">
          <TextBlock x:Name="v" Text="✓" FontSize="12" FontWeight="Bold" Foreground="#0A1530" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="q" Property="Background" Value="White"/><Setter TargetName="q" Property="BorderBrush" Value="White"/><Setter TargetName="v" Property="Visibility" Value="Visible"/></Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="q" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="q" Property="Opacity" Value="0.4"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
    <Style x:Key="Chave" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="{StaticResource Texto}"/><Setter Property="Background" Value="{StaticResource Cartao}"/><Setter Property="BorderBrush" Value="{StaticResource Borda}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="c" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="12" Padding="11,6">
          <Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ContentPresenter VerticalAlignment="Center"/>
            <Border x:Name="t" Grid.Column="1" Width="36" Height="20" CornerRadius="10" Background="#2B3F70" VerticalAlignment="Center" Margin="8,0,0,0">
              <Ellipse x:Name="p" Width="14" Height="14" Fill="#B4C3E2" HorizontalAlignment="Left" Margin="3,0"/></Border>
          </Grid></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="{StaticResource Destaque}"/>
            <Setter TargetName="p" Property="HorizontalAlignment" Value="Right"/><Setter TargetName="p" Property="Fill" Value="{StaticResource Fundo}"/></Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="c" Property="Opacity" Value="0.45"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="ChavePerigo" TargetType="CheckBox" BasedOn="{StaticResource Chave}"><Setter Property="Background" Value="#241329"/><Setter Property="BorderBrush" Value="#6B2A44"/></Style>
    <Style x:Key="Marca" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="{StaticResource Texto}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="c" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="10,7">
          <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <Border x:Name="q" Width="18" Height="18" CornerRadius="5" BorderThickness="1.5" BorderBrush="#7F95C6" Background="Transparent" VerticalAlignment="Center" Margin="0,0,10,0">
              <TextBlock x:Name="v" Text="✓" FontSize="12" FontWeight="Bold" Foreground="{StaticResource Fundo}" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Hidden"/></Border>
            <ContentPresenter Grid.Column="1" VerticalAlignment="Center"/></Grid></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="#7FA2F0"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="q" Property="Background" Value="{StaticResource Destaque}"/><Setter TargetName="q" Property="BorderBrush" Value="{StaticResource Destaque}"/>
            <Setter TargetName="v" Property="Visibility" Value="Visible"/><Setter TargetName="c" Property="BorderBrush" Value="{StaticResource Destaque}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="c" Property="Opacity" Value="0.45"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Alca" TargetType="Button"><Setter Property="Cursor" Value="Hand"/><Setter Property="Width" Value="34"/></Style>
    <Style x:Key="ItemLimpo" TargetType="ListBoxItem"><Setter Property="Focusable" Value="False"/><Setter Property="Padding" Value="4,1"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border Padding="{TemplateBinding Padding}"><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter></Style>
'@
$script:XmlNs = 'xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"'

function New-Janela([string]$Xaml) {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    return [Windows.Markup.XamlReader]::Parse($Xaml.Replace('<!--ESTILOS-->', $script:XamlEstilos))
}

function Get-XamlCartao([string]$Id, [string]$Icone, [string]$Titulo, [string]$Descricao, [bool]$Selo) {
    $s = if ($Selo) { '<Border Background="#22376B" CornerRadius="6" Padding="6,0" Margin="6,0,0,0" VerticalAlignment="Center" ToolTip="Precisa da tarefa do sistema (Instalar.bat)"><TextBlock Text="sistema" FontSize="10" Foreground="#DCE6FB"/></Border>' } else { '' }
    return @"
<CheckBox x:Name="chk_$Id" Style="{StaticResource Chave}" Margin="0,0,6,6"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="28"/><ColumnDefinition/></Grid.ColumnDefinitions>
  <TextBlock Text="$Icone" FontSize="17" VerticalAlignment="Center" Foreground="{StaticResource Destaque}" FontFamily="Segoe UI Emoji"/>
  <StackPanel Grid.Column="1"><StackPanel Orientation="Horizontal"><TextBlock Text="$Titulo" FontSize="13" FontWeight="SemiBold"/>$s</StackPanel>
  <TextBlock Text="$Descricao" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel></Grid></CheckBox>
"@
}
function Get-XamlNavegador([string]$Id, [string]$Nome) {
    return @"
<CheckBox x:Name="nav_$Id" Style="{StaticResource ChavePerigo}" Margin="0,0,0,6" IsEnabled="False"><StackPanel>
  <TextBlock Text="$Nome" FontSize="13" FontWeight="SemiBold"/><TextBlock x:Name="navtxt_$Id" Text="verificando…" FontSize="11" Foreground="#D9B5C0"/></StackPanel></CheckBox>
"@
}
function Get-XamlAlca([string]$Nome, [string]$Texto, [string]$Seta, [string]$Cantos, [string]$Fundo, [string]$Coluna, [string]$Dica) {
    return @"
   <Button x:Name="$Nome" Grid.Column="$Coluna" Style="{StaticResource Alca}" ToolTip="$Dica" AutomationProperties.Name="$Texto" Content="$Seta">
     <Button.Template><ControlTemplate TargetType="Button">
       <Border x:Name="b" Background="$Fundo" CornerRadius="$Cantos">
         <StackPanel VerticalAlignment="Center"><TextBlock Text="{TemplateBinding Content}" FontSize="22" Foreground="White" HorizontalAlignment="Center"/>
           <TextBlock Text="$Texto" FontSize="14" FontWeight="SemiBold" Foreground="White" HorizontalAlignment="Center" Margin="0,8,0,0"><TextBlock.LayoutTransform><RotateTransform Angle="90"/></TextBlock.LayoutTransform></TextBlock></StackPanel></Border>
       <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.8"/></Trigger>
         <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.8"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
"@
}

# Medidas da janela. A janela real é larga e TRANSPARENTE; só a parte visível estica. Assim a
# animação é lisa (não redimensiona janela do Windows) e nunca sobra espaço vazio aparecendo.
$script:LarguraMeio = 618
$script:LarguraAlca = 34
$script:LarguraPainel = 420

function Show-Interface([bool]$AppsAdmin = $false, [string[]]$Preselecao = @()) {
    # $AppsAdmin: janela de administrador, só com a lista de apps do PC inteiro
    Initialize-Nativo; Initialize-Pastas
    $cfg = Import-Config (Join-Path $script:PastaScript 'config.json')
    $esc = { param($t) [Security.SecurityElement]::Escape($t) }
    $cartoes = (Get-XamlCartao 'areaDeTrabalho' '🖥' 'Área de Trabalho' 'Limpa, recria atalhos e alinha.' $true) +
        (Get-XamlCartao 'downloadsEDocumentos' '📁' 'Downloads e Documentos' "Arquivos sem uso há $($cfg.Dias) dias." $false) +
        (Get-XamlCartao 'projetosAntigos' '🧩' 'Projetos antigos' "Projetos sem uso há $($cfg.DiasProjetos) dias." $false) +
        (Get-XamlCartaoCaches) +
        (Get-XamlCartao 'temporarios' '🧹' 'Temporários' 'Temp do usuário e do Windows.' $true) +
        (Get-XamlCartao 'prefetch' '⚡' 'Prefetch' 'A próxima abertura fica mais lenta.' $true) +
        (Get-XamlCartao 'esvaziarLixeira' '🗑' 'Esvaziar Lixeira' "Só itens com mais de $($cfg.DiasLixeira) dias." $false)
    $navs = ''
    $defs = Get-DefNavegadores
    foreach ($n in $defs.Keys) { $navs += Get-XamlNavegador $n $defs[$n].Nome }

    $xaml = @"
<Window $($script:XmlNs) Title="Arruma PC" Height="704" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" WindowStartupLocation="Manual" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS--></Window.Resources>
  <Border x:Name="raiz" HorizontalAlignment="Left" Background="{StaticResource Fundo}" CornerRadius="18" BorderBrush="{StaticResource Borda}" BorderThickness="1">
  <Grid>
   <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition x:Name="colLimpeza" Width="$($script:LarguraMeio)"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
$(Get-XamlAlca 'alcaE' 'Limpeza Intensa' '‹' '17,0,0,17' '#3A1A2E' '0' 'Mostrar ou esconder a Limpeza Intensa')

   <Border x:Name="clipE" Grid.Column="1" Width="0" ClipToBounds="True">
    <Grid x:Name="painelIntensa" HorizontalAlignment="Right" Visibility="Collapsed">
     <Grid Margin="16,0,10,18">
      <Grid.RowDefinitions><RowDefinition Height="66"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <StackPanel x:Name="cabecalhoInt" VerticalAlignment="Center" Background="Transparent"><TextBlock Text="Limpeza Intensa" FontSize="20" FontWeight="Bold" Foreground="White"/>
        <TextBlock Text="Zona de perigo" FontSize="12.5" Foreground="#FF9DAE"/></StackPanel>
      <Border Grid.Row="1" Background="#2E1226" BorderBrush="#7A3145" BorderThickness="1" CornerRadius="12" Padding="13,9" Margin="0,0,0,12">
        <TextBlock Text="⚠ O que sai daqui não vai para a Lixeira e não volta. Sempre mostro o que será apagado e pergunto se você tem certeza." TextWrapping="Wrap" FontSize="12" Foreground="#FFD3DB"/></Border>
      <StackPanel Grid.Row="2"><TextBlock Text="Usuários dos navegadores" FontSize="14" FontWeight="SemiBold" Foreground="White"/>
        <TextBlock Text="Contas, senhas, cookies, histórico e extensões deste usuário." FontSize="11.5" Foreground="#D9B5C0" TextWrapping="Wrap" Margin="0,0,0,7"/>
        <StackPanel x:Name="navegadores">$navs</StackPanel></StackPanel>
      <Button x:Name="limparNav" Grid.Row="3" Style="{StaticResource BotaoPerigo}" Margin="0,4,0,0" Content="Limpar navegadores" IsEnabled="False"/>
      <Border Grid.Row="5" Background="#241329" BorderBrush="#6B2A44" BorderThickness="1" CornerRadius="12" Padding="14,11">
        <StackPanel><TextBlock Text="Todos os projetos do disco" FontSize="14" FontWeight="SemiBold" Foreground="White"/>
          <TextBlock Text="Busca em todos os discos e usuários. Você escolhe o que apagar. Pede administrador." FontSize="11.5" Foreground="#D9B5C0" TextWrapping="Wrap" Margin="0,2,0,9"/>
          <Button x:Name="abrirProjetos" Style="{StaticResource BotaoPerigo}" Content="Procurar projetos…"/></StackPanel></Border>
     </Grid></Grid></Border>

   <Grid x:Name="painelLimpeza" Grid.Column="2" Margin="18,0,16,14">
    <Grid.RowDefinitions><RowDefinition Height="64"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid x:Name="cabecalho" Background="Transparent">
      <StackPanel VerticalAlignment="Center"><TextBlock Text="Arruma PC" FontSize="23" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
        <TextBlock FontSize="12.5" Foreground="{StaticResource Suave}" Text="$(& $esc "$env:COMPUTERNAME  •  $env:USERNAME")"/></StackPanel>
      <Button x:Name="ajustes" Style="{StaticResource BotaoFraco}" Width="34" Height="34" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,42,0" ToolTip="Configurações" AutomationProperties.Name="Configurações">
        <Button.Template><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="17" Background="Transparent"><TextBlock Text="⚙" FontFamily="Segoe UI Symbol" FontSize="18" Foreground="#B4C3E2" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
      <Button x:Name="ajuda" Style="{StaticResource BotaoFraco}" Width="34" Height="34" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,80,0" ToolTip="Guia rápido: como usar" AutomationProperties.Name="Guia rápido">
        <Button.Template><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="17" Background="Transparent"><TextBlock Text="?" FontFamily="Segoe UI" FontWeight="Bold" FontSize="17" Foreground="#B4C3E2" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="Background" Value="#2B3F70"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
      <Button x:Name="fechar" Style="{StaticResource BotaoX}" ToolTip="Fechar (Esc). Se algo estiver rodando, continua em segundo plano."/>
    </Grid>
    <UniformGrid Grid.Row="1" x:Name="cartoes" Columns="2" Margin="0,0,-6,0">$cartoes
      <Border CornerRadius="12" BorderBrush="{StaticResource Borda}" BorderThickness="1" Margin="0,0,6,6" Padding="12,6"><StackPanel VerticalAlignment="Center"><TextBlock Text="Tarefa do sistema" FontSize="12" Foreground="{StaticResource Suave}"/><TextBlock x:Name="seloTexto" FontSize="12.5" FontWeight="SemiBold" Foreground="White" TextTrimming="CharacterEllipsis"/></StackPanel></Border></UniformGrid>
    <StackPanel Grid.Row="2" Margin="0,3,0,7">
      <Grid Margin="0,0,0,5"><TextBlock x:Name="etapa" Text="Pronto para começar." FontSize="12.5" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis" Margin="0,0,170,0"/>
        <TextBlock x:Name="contador" Text="0 KB limpos" FontSize="13" FontWeight="Bold" Foreground="{StaticResource Destaque}" HorizontalAlignment="Right"/></Grid>
      <ProgressBar x:Name="barra"/></StackPanel>
    <Border Grid.Row="3" Background="#060E22" CornerRadius="12" BorderBrush="{StaticResource Borda}" BorderThickness="1" Padding="4">
      <ListBox x:Name="log" Background="Transparent" BorderThickness="0" Foreground="#CBD7F0" FontSize="11.5" ItemContainerStyle="{StaticResource ItemLimpo}"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingStackPanel.IsVirtualizing="True" VirtualizingStackPanel.VirtualizationMode="Recycling">
        <ListBox.Template><ControlTemplate TargetType="ListBox"><ScrollViewer x:Name="rolagem" CanContentScroll="True" Focusable="False" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer></ControlTemplate></ListBox.Template>
        <ListBox.ItemTemplate><DataTemplate><TextBlock Text="{Binding}" TextWrapping="Wrap"/></DataTemplate></ListBox.ItemTemplate>
      </ListBox></Border>
    <Grid Grid.Row="4" Margin="0,11,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="12"/><ColumnDefinition Width="1.6*"/></Grid.ColumnDefinitions>
      <Button x:Name="simular" Style="{StaticResource BotaoFraco}" Content="Simular"/>
      <Button x:Name="arrumar" Grid.Column="2" Style="{StaticResource Botao}" Content="Arrumar agora"/></Grid>
    <Border Grid.Row="5" Background="{StaticResource Cartao}" CornerRadius="12" BorderBrush="{StaticResource Borda}" BorderThickness="1" Margin="0,11,0,0" Padding="12,8">
      <Grid x:Name="manutencao"><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
        <StackPanel VerticalAlignment="Center" Margin="0,0,10,0"><TextBlock Text="Manutenção" FontSize="13" FontWeight="SemiBold" Foreground="White"/><TextBlock x:Name="versao" FontSize="11" Foreground="{StaticResource Suave}"/></StackPanel>
        <Button x:Name="drivers" Grid.Column="1" Height="34" FontSize="12.5" Margin="4,0" Style="{StaticResource BotaoFraco}" Content="Drivers"/>
        <Button x:Name="reparar" Grid.Column="2" Height="34" FontSize="12.5" Margin="4,0" Style="{StaticResource BotaoFraco}" Content="Reparar Windows"/>
        <Button x:Name="atualizar" Grid.Column="3" Height="34" FontSize="12.5" Margin="4,0,0,0" Style="{StaticResource BotaoFraco}" Content="Atualizar app"/></Grid></Border>
   </Grid>

   <Border x:Name="clipD" Grid.Column="3" Width="0" ClipToBounds="True">
    <Grid x:Name="painelApps" HorizontalAlignment="Left" Visibility="Collapsed">
     <Grid Margin="10,0,16,18">
      <Grid.RowDefinitions><RowDefinition Height="66"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Grid x:Name="cabecalhoApps" Background="Transparent">
        <StackPanel VerticalAlignment="Center"><TextBlock x:Name="tituloApps" Text="Apps do PC" FontSize="20" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
          <TextBlock x:Name="totalApps" Text="" FontSize="12.5" Foreground="{StaticResource Suave}"/></StackPanel>
        <Button x:Name="fecharApps" Style="{StaticResource BotaoX}" ToolTip="Fechar" Visibility="Collapsed"/></Grid>
      <Grid Grid.Row="1" Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="8"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="6"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
        <Border Background="#060E22" CornerRadius="10" BorderBrush="{StaticResource Borda}" BorderThickness="1" Height="36"><Grid>
          <TextBlock x:Name="buscaDica" Text="Procurar app…" Foreground="#8296C2" FontSize="13" VerticalAlignment="Center" Margin="13,0" IsHitTestVisible="False"/>
          <TextBox x:Name="busca" Background="Transparent" BorderThickness="0" Foreground="White" CaretBrush="White" FontSize="13" VerticalContentAlignment="Center" Padding="8,0"/></Grid></Border>
        <Button x:Name="ordenar" Grid.Column="2" Height="36" Style="{StaticResource BotaoFraco}" FontSize="12" Content="A–Z" ToolTip="Trocar a ordem: nome ou tamanho"/>
        <Button x:Name="atualizarApps" Grid.Column="4" Height="36" Style="{StaticResource BotaoFraco}" FontSize="14" Content="↻" ToolTip="Ler os apps de novo"/></Grid>
      <ListBox x:Name="listaApps" Grid.Row="2" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemLimpo}" Margin="-4,0,0,0"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingStackPanel.IsVirtualizing="True" VirtualizingStackPanel.VirtualizationMode="Recycling">
        <ListBox.Template><ControlTemplate TargetType="ListBox"><ScrollViewer CanContentScroll="True" VirtualizingPanel.ScrollUnit="Pixel" Focusable="False" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer></ControlTemplate></ListBox.Template>
        <ListBox.ItemTemplate><DataTemplate>
          <CheckBox Style="{StaticResource Marca}" IsChecked="{Binding Marcado, Mode=TwoWay}" IsEnabled="{Binding Pode}" ToolTip="{Binding Dica}" ToolTipService.ShowOnDisabled="True" Margin="0,0,4,4">
            <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <Border Width="30" Height="30" CornerRadius="8" Background="#22376B" Margin="0,0,10,0"><TextBlock Text="{Binding Inicial}" FontWeight="Bold" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
              <StackPanel Grid.Column="1" VerticalAlignment="Center"><TextBlock Text="{Binding Nome}" FontSize="13" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                <TextBlock Text="{Binding Detalhe}" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel>
              <TextBlock Grid.Column="2" Text="{Binding TamanhoTexto}" FontSize="12" Foreground="White" VerticalAlignment="Center" Margin="8,0,0,0"/></Grid>
          </CheckBox></DataTemplate></ListBox.ItemTemplate>
      </ListBox>
      <StackPanel Grid.Row="3" Margin="0,8,0,0"><TextBlock x:Name="statusApps" FontSize="12.5" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis" Margin="0,0,0,6" Text=" "/>
        <ProgressBar x:Name="barraApps"/></StackPanel>
      <Button x:Name="desinstalar" Grid.Row="4" Margin="0,14,0,0" Style="{StaticResource Botao}" Content="Desinstalar" IsEnabled="False"/>
     </Grid></Grid></Border>
$(Get-XamlAlca 'alca' 'Apps' '›' '0,17,17,0' '#122145' '4' 'Mostrar ou esconder os apps do PC')

   <Border x:Name="painelDrivers" Grid.ColumnSpan="9" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed">
     <Border Background="{StaticResource Fundo}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="16" Width="560" Margin="0,24" Padding="22,14">
       <Grid><Grid.RowDefinitions><RowDefinition Height="44"/><RowDefinition Height="1.3*"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
         <TextBlock Text="Drivers" FontSize="20" FontWeight="Bold" Foreground="White" VerticalAlignment="Center"/><Button x:Name="fecharDrivers" Style="{StaticResource BotaoX}" ToolTip="Fechar"/>
         <ListBox x:Name="listaHw" Grid.Row="1" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemLimpo}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"><ListBox.ItemTemplate><DataTemplate>
           <Border Background="{StaticResource Cartao}" CornerRadius="9" Padding="11,6" Margin="0,0,0,3"><StackPanel><TextBlock Text="{Binding Nome}" FontSize="12.5" FontWeight="SemiBold" Foreground="White" TextTrimming="CharacterEllipsis"/><TextBlock Text="{Binding Detalhe}" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel></Border></DataTemplate></ListBox.ItemTemplate></ListBox>
         <StackPanel Grid.Row="2" Margin="0,8"><WrapPanel x:Name="sitesGpu"/><TextBlock x:Name="dicaDrivers" FontSize="11.5" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Text="Para a placa de vídeo, o site do fabricante costuma ter versões mais novas que o Windows Update."/></StackPanel>
         <ListBox x:Name="listaDrv" Grid.Row="3" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource ItemLimpo}" ScrollViewer.HorizontalScrollBarVisibility="Disabled"><ListBox.ItemTemplate><DataTemplate>
           <CheckBox Style="{StaticResource Marca}" IsChecked="{Binding Marcado, Mode=TwoWay}" IsEnabled="{Binding Pode}" ToolTipService.ShowOnDisabled="True" ToolTip="{Binding Dica}" Margin="0,0,0,3"><StackPanel><TextBlock Text="{Binding Nome}" FontSize="12.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="{Binding Detalhe}" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel></CheckBox></DataTemplate></ListBox.ItemTemplate></ListBox>
         <StackPanel Grid.Row="4" Margin="0,8"><TextBlock x:Name="statusDrv" FontSize="12.5" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,0,0,6" Text=" "/><ProgressBar x:Name="barraDrv"/></StackPanel>
         <UniformGrid Grid.Row="5" Rows="1" Margin="-5,4,-5,0"><Button x:Name="buscarDrv" Margin="5,0" Style="{StaticResource BotaoFraco}" Content="Procurar atualizações"/><Button x:Name="instalarDrv" Margin="5,0" Style="{StaticResource Botao}" Content="Instalar" IsEnabled="False"/></UniformGrid>
       </Grid></Border></Border>
   <Border x:Name="painelCaches" Grid.ColumnSpan="9" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed">
     <Border Background="{StaticResource Fundo}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="16" Width="470" VerticalAlignment="Center" Padding="22,14,22,18">
       <StackPanel><Grid Height="44"><TextBlock Text="Quais caches limpar?" FontSize="20" FontWeight="Bold" Foreground="White" VerticalAlignment="Center"/><Button x:Name="fecharCaches" Style="{StaticResource BotaoX}" ToolTip="Fechar (Esc)"/></Grid>
         <TextBlock Text="Tudo aqui é apagado de vez, e os próprios programas recriam. O que estiver aberto é pulado." FontSize="12" Foreground="{StaticResource Suave}" TextWrapping="Wrap" Margin="0,0,0,10"/>
         $(Get-XamlSubCache 'cachesFerramentas' 'Adobe e Gradle' 'Cache de mídia do Adobe e do Gradle (Android Studio).')
         $(Get-XamlSubCache 'cachesBlender' 'Blender' 'Cache e código compilado dos add-ons.')
         $(Get-XamlSubCache 'lixoUnreal' 'Unreal: lixo dos projetos' 'Logs, autosaves e caches. O projeto fica.')
         $(Get-XamlSubCache 'cacheUnreal' 'Unreal: cache de shaders' 'Libera muito espaço, mas reabrir o projeto fica lento.')
         <Button x:Name="prontoCaches" Style="{StaticResource Botao}" Margin="0,8,0,0" Content="Pronto"/></StackPanel></Border></Border>
   <Border x:Name="painelAjuda" Grid.ColumnSpan="9" Background="#D9040A1A" CornerRadius="17" Visibility="Collapsed">
     <Border Background="{StaticResource Fundo}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="16" Width="600" Margin="0,24" Padding="22,14">
       <Grid><Grid.RowDefinitions><RowDefinition Height="44"/><RowDefinition Height="*"/></Grid.RowDefinitions>
         <TextBlock Text="Guia rápido" FontSize="20" FontWeight="Bold" Foreground="White" VerticalAlignment="Center"/><Button x:Name="fecharAjuda" Style="{StaticResource BotaoX}" ToolTip="Fechar (Esc)"/>
         <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="conteudoAjuda" Margin="0,4,10,8"/></ScrollViewer>
       </Grid></Border></Border>
   $($script:XamlSobre)
  </Grid></Border>
</Window>
"@
    $w = New-Janela $xaml
    $u = @{ W = $w; Cfg = $cfg; Trab = $null; TrabApps = $null; TrabLeve = $null; Plano = $null; Tarefas = $null; Confirmando = ''
            Linhas = (New-Object 'Collections.ObjectModel.ObservableCollection[string]'); Apps = @(); PorTamanho = $false; AbertoE = $false; AbertoD = $false
            Admin = $AppsAdmin; Preselecao = @($Preselecao); Escolhidos = @(); Navs = @(); Drv = @(); Painel = $script:LarguraPainel }
    foreach ($n in @('raiz', 'alcaE', 'clipE', 'painelIntensa', 'cabecalhoInt', 'navegadores', 'limparNav', 'abrirProjetos', 'colLimpeza', 'painelLimpeza', 'cabecalho', 'fechar', 'ajustes', 'cartoes', 'seloTexto', 'etapa', 'contador', 'barra', 'log',
            'simular', 'arrumar', 'manutencao', 'versao', 'drivers', 'reparar', 'atualizar', 'clipD', 'painelApps', 'cabecalhoApps', 'tituloApps', 'totalApps', 'fecharApps', 'busca', 'buscaDica', 'ordenar', 'atualizarApps',
            'listaApps', 'statusApps', 'barraApps', 'desinstalar', 'alca', 'painelDrivers', 'fecharDrivers', 'listaHw', 'sitesGpu', 'listaDrv', 'statusDrv', 'barraDrv', 'buscarDrv', 'instalarDrv', 'ajuda', 'painelAjuda', 'fecharAjuda', 'conteudoAjuda', 'painelCaches', 'fecharCaches', 'prontoCaches', 'escolherCaches', 'descCaches') + $script:NomesSobre) { $u[$n] = $w.FindName($n) }
    $script:UI = $u
    $u.Ocupado = { [bool]$script:UI.Trab -or ($script:UI.TrabApps -and $script:UI.TrabApps.Etapa -eq 'apps-desinstalar') }
    Initialize-Bandeja
    Initialize-Sobre
    $u.log.ItemsSource = $u.Linhas
    foreach ($t in $script:NomesTarefas.Keys) { $c = $w.FindName("chk_$t"); if ($c) { $c.IsChecked = [bool]$cfg.TarefasAuto[$t] } }
    Initialize-CartaoCaches $cfg
    $u.versao.Text = "versão $(Get-VersaoLocal)"
    if (Test-Admin) { $u.seloTexto.Text = 'rodando como admin ✔' }
    elseif ($null -ne (Get-TarefaAgendada $script:TarefaReal)) { $u.seloTexto.Text = 'instalada ✔' }
    else {
        $u.seloTexto.Text = 'não instalada'
        $c = $w.FindName('chk_prefetch'); $c.IsChecked = $false; $c.IsEnabled = $false
    }
    if (-not $cfg.MostrarApps) { $u.alca.Visibility = 'Collapsed' }
    if (-not $cfg.MostrarIntensa) { $u.alcaE.Visibility = 'Collapsed' }

    # --- tamanho e posição: a janela transparente cabe na tela; o visível começa no centro
    $tela = [Windows.SystemParameters]::WorkArea
    $base = $script:LarguraMeio + 2 * $script:LarguraAlca + 2
    $u.Painel = [math]::Max(250, [math]::Min($script:LarguraPainel, $tela.Width - $base))
    $u.painelApps.Width = $u.Painel; $u.painelIntensa.Width = $u.Painel
    if ($AppsAdmin) {
        $u.painelLimpeza.Visibility = 'Collapsed'; $u.alca.Visibility = 'Collapsed'; $u.alcaE.Visibility = 'Collapsed'
        $u.colLimpeza.Width = New-Object Windows.GridLength 0
        $u.painelApps.Visibility = 'Visible'; $u.fecharApps.Visibility = 'Visible'
        $u.tituloApps.Text = 'Apps do PC (administrador)'
        $u.clipD.Width = $u.Painel
        $u.sobreCaixa.Width = $u.Painel - 24
        $w.Width = $u.Painel + 4
    } else {
        $w.Width = [math]::Min($tela.Width, $base + 2 * $u.Painel)
        $u.Folga = $w.Width - $base
        $u.raiz.Margin = New-Object Windows.Thickness ($u.Folga / 2), 0, 0, 0
    }
    $w.Left = $tela.Left + ($tela.Width - $w.Width) / 2
    $w.Top = $tela.Top + [math]::Max(0, ($tela.Height - $w.Height) / 2)

    # --- eventos
    foreach ($c in $u.cabecalho, $u.cabecalhoApps, $u.cabecalhoInt) { $c.Add_MouseLeftButtonDown({ try { $script:UI.W.DragMove() } catch { } }) }
    $u.fechar.Add_Click({ Request-Fechar })
    $u.fecharApps.Add_Click({ Request-Fechar })
    $u.ajustes.Add_Click({ Open-Ajustes })
    $u.ajuda.Add_Click({ Show-GuiaRapido })
    $u.escolherCaches.Add_Click({ $script:UI.painelCaches.Visibility = 'Visible' })
    $u.fecharCaches.Add_Click({ $script:UI.painelCaches.Visibility = 'Collapsed' })
    $u.prontoCaches.Add_Click({ $script:UI.painelCaches.Visibility = 'Collapsed' })
    foreach ($k in $script:SubCaches.Keys) { $w.FindName("sub_$k").Add_Click({ Update-CartaoCaches }) }
    $u.fecharAjuda.Add_Click({ $script:UI.painelAjuda.Visibility = 'Collapsed' })
    $u.simular.Add_Click({ Start-Etapa 'simular' $null })
    $u.arrumar.Add_Click({
            if ($script:UI.Trab) { $script:UI.Trab.Sinal.Cancelar = $true; $script:UI.arrumar.IsEnabled = $false; $script:UI.etapa.Text = 'Cancelando…' }
            else { Start-Etapa 'planejar' $null }
        })
    $u.alca.Add_Click({ Set-Gavetas $script:UI.AbertoE (-not $script:UI.AbertoD) 'D' })
    $u.alcaE.Add_Click({ Set-Gavetas (-not $script:UI.AbertoE) $script:UI.AbertoD 'E' })
    # Apps
    $u.atualizarApps.Add_Click({ Start-EtapaApps 'apps-listar' })
    $u.ordenar.Add_Click({ $script:UI.PorTamanho = -not $script:UI.PorTamanho; $script:UI.ordenar.Content = $(if ($script:UI.PorTamanho) { 'Tamanho' } else { 'A–Z' }); Update-ListaApps })
    $u.busca.Add_TextChanged({ $script:UI.buscaDica.Visibility = $(if ($script:UI.busca.Text) { 'Hidden' } else { 'Visible' }); Update-ListaApps })
    $u.listaApps.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] { Update-Botoes })
    $u.desinstalar.Add_Click({
            $u = $script:UI
            if ($u.TrabApps) { $u.TrabApps.Sinal.Cancelar = $true; $u.desinstalar.IsEnabled = $false; $u.statusApps.Text = 'Parando depois do app atual…' }
            else { Request-Desinstalacao }
        })
    # Limpeza Intensa
    $u.navegadores.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] { Update-Botoes })
    $u.limparNav.Add_Click({ Request-Navegadores })
    $u.abrirProjetos.Add_Click({ Start-Extra 'projetos-abrir' $null 'Continue na janela "Projetos no disco"…' })
    # Manutenção
    $u.drivers.Add_Click({ $script:UI.painelDrivers.Visibility = 'Visible'; if (-not $script:UI.listaHw.ItemsSource) { Start-Leve 'drivers-listar' } })
    $u.fecharDrivers.Add_Click({ Request-Fechar })
    $u.buscarDrv.Add_Click({ Start-Extra 'drivers-buscar' $null 'Procurando drivers no Windows Update…' })
    $u.listaDrv.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] { Update-Botoes })
    $u.instalarDrv.Add_Click({ Request-Drivers })
    $u.reparar.Add_Click({
            Show-Pergunta 'reparo' 'Reparar o Windows' '' "Rápido (segundos): solta teclas presas, tira bloqueios da tecla Windows, desliga as Teclas de Aderência e reinicia o Explorer. As pastas abertas serão fechadas.`n`nProfundo (15 a 40 minutos): DISM e SFC, pela tarefa do sistema. Não dá para interromper depois de começar." 'Reparo rápido' '' {
                Start-Extra 'reparo-rapido' $null 'Reparo rápido…'
            } 'Profundo' { Start-Extra 'reparo-profundo' $null 'Reparo profundo: pode levar 40 minutos…' }
        })
    $u.atualizar.Add_Click({
            Show-Pergunta 'atualizar' 'Atualizar o Arruma PC' '' "Versão atual: $(Get-VersaoLocal)`n`nO seu config.json e os logs são preservados, e a versão atual fica guardada em backup." 'Procurar no GitHub' '' {
                Start-Extra 'atualizar-verificar' $null 'Consultando o GitHub…'
            } 'Arquivo .zip' {
                $d = New-Object Microsoft.Win32.OpenFileDialog
                $d.Title = 'Escolha o ArrumaPC.zip'; $d.Filter = 'Pacote do ArrumaPC (*.zip)|*.zip'
                if ($d.ShowDialog($script:UI.W)) { Start-Extra 'atualizar-arquivo' $d.FileName 'Conferindo o pacote…' }
            }
        })

    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(100)
    $rel.Add_Tick({
            try { Update-Bandeja; Update-Interface } catch { $script:UI.etapa.Text = $_.Exception.Message }
            try { Update-PainelApps; Update-Leve } catch { $script:UI.statusApps.Text = $_.Exception.Message }
        })
    $rel.Start()
    if ($AppsAdmin) { Start-EtapaApps 'apps-listar' }
    Update-Botoes
    Invoke-Janela $w
    $rel.Stop()
}

function Open-Ajustes {
    # Janela separada, como usuário comum. O que for salvo vale na próxima abertura do app.
    $ps = Join-Path ([Environment]::GetFolderPath('Windows')) 'System32\WindowsPowerShell\v1.0\powershell.exe'
    Start-Process -FilePath $ps -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$($script:ArquivoScript)`" /config"
    $script:UI.etapa.Text = 'Configurações abertas. Feche e abra o Arruma PC para usar o que mudar.'
}

# ---------- o que pode ser clicado (só uma operação por vez) ----------
function Update-Botoes {
    $u = $script:UI
    $limpando = [bool]$u.Trab
    $apps = [bool]$u.TrabApps
    $desinst = $apps -and $u.TrabApps.Etapa -eq 'apps-desinstalar'
    $livre = -not $limpando -and -not $desinst
    $u.cartoes.IsEnabled = $livre; $u.simular.IsEnabled = $livre; $u.manutencao.IsEnabled = $livre
    $u.navegadores.IsEnabled = $livre; $u.abrirProjetos.IsEnabled = $livre
    $cancelavel = $limpando -and $u.Trab.Etapa -in 'simular', 'planejar', 'executar', 'navegadores-limpar'
    $u.arrumar.IsEnabled = ($livre -or $cancelavel)
    $u.arrumar.Content = $(if ($limpando -and $cancelavel) { 'Cancelar' } elseif ($limpando) { 'Trabalhando…' } else { 'Arrumar agora' })
    $n = 0; $b = [long]0
    foreach ($a in $u.Apps) { if ($a.Marcado) { $n++; $b += $a.Bytes } }
    $u.atualizarApps.IsEnabled = -not $apps
    $u.listaApps.IsEnabled = -not $apps
    $u.desinstalar.IsEnabled = $desinst -or (-not $apps -and -not $limpando -and $n -gt 0)
    $u.desinstalar.Content = $(if ($desinst) { 'Parar' } elseif ($n) { "Desinstalar ($n)" } else { 'Desinstalar' })
    if (-not $apps) {
        $u.statusApps.Text = $(if ($n) { "Selecionados: $n" + $(if ($b) { "  •  ≈ $(Format-Tamanho $b)" }) } else { 'Marque os apps que quer desinstalar.' })
    }
    $nv = @(Get-NavsMarcados).Count
    $u.limparNav.IsEnabled = $livre -and $nv -gt 0
    $u.limparNav.Content = $(if ($nv) { "Limpar navegadores ($nv)" } else { 'Limpar navegadores' })
    $dv = @($u.Drv | Where-Object { $_.Marcado }).Count
    $u.buscarDrv.IsEnabled = $livre; $u.listaDrv.IsEnabled = $livre
    $u.instalarDrv.IsEnabled = $livre -and $dv -gt 0
    $u.instalarDrv.Content = $(if ($dv) { "Instalar ($dv)" } else { 'Instalar' })
}

# ---------- gavetas laterais ----------
function Set-Gavetas([bool]$E, [bool]$D, [string]$Qual) {
    $u = $script:UI
    if ($u.Admin) { return }
    # Se as duas não couberem na tela, abrir uma recolhe a outra
    if ($E -and $D -and $u.Folga -lt 2 * $u.Painel) { if ($Qual -eq 'E') { $D = $false } else { $E = $false } }
    $u.AbertoE = $E; $u.AbertoD = $D
    $u.alca.Content = $(if ($D) { '‹' } else { '›' })
    $u.alcaE.Content = $(if ($E) { '›' } else { '‹' })
    $lE = $(if ($E) { $u.Painel } else { 0 }); $lD = $(if ($D) { $u.Painel } else { 0 })
    if ($E) { $u.painelIntensa.Visibility = 'Visible' }
    if ($D) { $u.painelApps.Visibility = 'Visible' }
    # A parte do meio fica parada sempre que houver espaço dos dois lados
    $m = [math]::Max(0, [math]::Min($u.Folga / 2 - $lE, $u.Folga - $lE - $lD))
    $u.W.UpdateLayout()
    $u.Pendente = @{ E = [double]$lE; D = [double]$lD; M = [double]$m }
    [void]$u.W.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ContextIdle, [Action] {
            $u = $script:UI; $p = $u.Pendente
            if (-not $p) { return }
            $u.Pendente = $null
            Start-Deslize $u.clipE ([Windows.FrameworkElement]::WidthProperty) 'DoubleAnimation' $p.E $null
            Start-Deslize $u.clipD ([Windows.FrameworkElement]::WidthProperty) 'DoubleAnimation' $p.D $null
            Start-Deslize $u.raiz ([Windows.FrameworkElement]::MarginProperty) 'ThicknessAnimation' (New-Object Windows.Thickness $p.M, 0, 0, 0) {
                # Só lê as listas depois que a gaveta terminou de abrir, para a animação não engasgar
                $u = $script:UI
                if (-not $u.AbertoD) { $u.painelApps.Visibility = 'Collapsed' } elseif (-not $u.Apps.Count -and -not $u.TrabApps) { Start-EtapaApps 'apps-listar' }
                if (-not $u.AbertoE) { $u.painelIntensa.Visibility = 'Collapsed' } elseif (-not $u.Navs.Count -and -not $u.TrabLeve) { Start-Leve 'navegadores-ver' }
            }
        })
}
function Start-Deslize($Elemento, $Propriedade, [string]$Tipo, $Para, $AoTerminar) {
    $a = New-Object "Windows.Media.Animation.$Tipo"
    $a.From = $Elemento.GetValue($Propriedade); $a.To = $Para
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(260))
    $a.EasingFunction = New-Object Windows.Media.Animation.CubicEase
    # No fim, fixa o valor e solta a animação. Se outra já começou (clique duplo), não faz nada.
    $estado = $script:UI; $chave = "alvo$($Elemento.Name)"; $marca = [guid]::NewGuid()
    $estado[$chave] = $marca
    $a.Add_Completed({
            if ($estado[$chave] -ne $marca) { return }
            $Elemento.SetValue($Propriedade, $Para)
            $Elemento.BeginAnimation($Propriedade, $null)
            if ($AoTerminar) { & $AoTerminar }
        }.GetNewClosure())
    $Elemento.BeginAnimation($Propriedade, $a)
}

# ---------- apps ----------
function Update-ListaApps {
    $u = $script:UI
    $f = $u.busca.Text.Trim()
    $l = @($u.Apps | Where-Object { -not $f -or $_.Nome.IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0 -or $_.Detalhe.IndexOf($f, [StringComparison]::CurrentCultureIgnoreCase) -ge 0 })
    $l = @(if ($u.PorTamanho) { $l | Sort-Object @{ e = 'Bytes'; Descending = $true }, Nome } else { $l | Sort-Object Nome })
    # Vetor tipado: sem o "embrulho" do PowerShell, senão o WPF não percebe as marcações
    $u.listaApps.ItemsSource = [ArrumaPC.App[]]$l
    $u.totalApps.Text = "$($u.Apps.Count) apps" + $(if ($f) { "  •  $($l.Count) encontrados" })
}

function Start-EtapaApps([string]$Etapa) {
    $u = $script:UI
    if ($u.TrabApps) { return }
    if ($Etapa -eq 'apps-desinstalar' -and $u.Trab) { return }
    $u.barraApps.Value = 0; $u.barraApps.IsIndeterminate = $true
    $u.statusApps.Text = $(if ($Etapa -eq 'apps-listar') { 'Lendo os apps do PC…' } else { 'Começando…' })
    $u.TrabApps = Start-Trabalho $Etapa ([string[]]$u.Escolhidos) $u.Admin
    Update-Botoes
}

function Request-Desinstalacao {
    $u = $script:UI
    $sel = @($u.Apps | Where-Object { $_.Marcado -and $_.Pode })
    if (-not $sel.Count) { return }
    $u.Escolhidos = @($sel | ForEach-Object { $_.Id })
    # Só apps do PC inteiro e sem admin: quem confirma é a janela de administrador (evita confirmar duas vezes)
    if (-not (Test-Admin) -and -not @($sel | Where-Object { $_.Escopo -ne 'maquina' }).Count) { Start-EtapaApps 'apps-desinstalar'; return }
    $b = [long]0; foreach ($a in $sel) { $b += $a.Bytes }
    $l = @($sel | Select-Object -First 10 | ForEach-Object { "• $($_.Nome)" })
    if ($sel.Count -gt 10) { $l += "…e mais $($sel.Count - 10)" }
    $l += ''
    $jan = @($sel | Where-Object { -not $_.Silencioso }).Count
    if ($jan) { $l += "$jan abre(m) o próprio desinstalador: siga a janela." }
    if (-not (Test-Admin) -and @($sel | Where-Object { $_.Escopo -eq 'maquina' }).Count) { $l += 'O Windows vai pedir administrador uma vez para os apps do PC inteiro.' }
    $l += 'Não dá para desfazer. Feche os apps antes.'
    Show-Pergunta 'apps' $(if ($sel.Count -eq 1) { 'Desinstalar este app?' } else { "Desinstalar $($sel.Count) apps?" }) $(if ($b) { "≈ $(Format-Tamanho $b)" } else { '' }) ($l -join "`n") 'Desinstalar' '' { Start-EtapaApps 'apps-desinstalar' }
}

function Update-PainelApps {
    $u = $script:UI
    if (-not $u.TrabApps) { return }
    Read-Trabalho $u.TrabApps {
        param($m)
        switch ($m.Tipo) {
            'log'       { $script:UI.Linhas.Add($m.Texto) }
            'etapa'     { $script:UI.statusApps.Text = $m.Texto; Set-TextoBandeja $m.Texto }
            'progresso' { $script:UI.barraApps.IsIndeterminate = $false; $script:UI.barraApps.Maximum = $m.Maximo; $script:UI.barraApps.Value = $m.Valor }
        }
    }
    if (-not $u.TrabApps.Fim) { return }
    $f = $u.TrabApps.Fim; $etapa = $u.TrabApps.Etapa
    Close-Trabalho $u.TrabApps
    $u.TrabApps = $null
    $u.barraApps.IsIndeterminate = $false; $u.barraApps.Value = 0
    if ($f.Apps) {
        # Mantém marcado o que já estava (ao atualizar a lista)
        $marc = @{}; foreach ($a in $u.Apps) { if ($a.Marcado -and $etapa -eq 'apps-listar') { $marc[$a.Id] = 1 } }
        foreach ($i in $u.Preselecao) { $marc[$i] = 1 }
        $u.Preselecao = @()
        $u.Apps = @($f.Apps)
        foreach ($a in $u.Apps) { if ($a.Pode -and $marc.ContainsKey($a.Id)) { $a.Marcado = $true } }
        Update-ListaApps
    }
    Update-Botoes
    if (-not $f.Ok) { Show-Aviso 'Não deu para continuar' '' $f.Erro; Complete-Bandeja 'Arruma PC' $f.Erro $false; return }
    if ($etapa -eq 'apps-desinstalar') {
        $bons = @($f.Resultados | Where-Object { $_.Ok })
        $b = [long]0; foreach ($r in $bons) { $b += $r.Bytes }
        $t = @($f.Resultados | ForEach-Object { "$(if ($_.Ok) { '✔' } else { '✖' }) $($_.Nome): $($_.Texto)" })
        if (-not $t) { $t = @('Nenhum app foi desinstalado.') }
        Show-Aviso "Desinstalados: $($bons.Count) de $(@($u.Escolhidos).Count)" $(if ($b) { "≈ $(Format-Tamanho $b)" } else { '' }) ($t -join "`n")
        Complete-Bandeja 'Apps' "Desinstalados: $($bons.Count) de $(@($u.Escolhidos).Count)." $false
        $u.Escolhidos = @()
    } elseif ($u.Admin -and @($u.Apps | Where-Object { $_.Marcado }).Count) { Request-Desinstalacao }
}

# ---------- leituras rápidas (navegadores, hardware) ----------
function Start-Leve([string]$Etapa) {
    $u = $script:UI
    if ($u.TrabLeve) { return }
    if ($Etapa -eq 'drivers-listar') { $u.statusDrv.Text = 'Lendo o hardware…'; $u.barraDrv.IsIndeterminate = $true }
    $u.TrabLeve = Start-Trabalho $Etapa $null $null
}
function Update-Leve {
    $u = $script:UI
    if (-not $u.TrabLeve) { return }
    Read-Trabalho $u.TrabLeve { param($m) }
    if (-not $u.TrabLeve.Fim) { return }
    $f = $u.TrabLeve.Fim
    Close-Trabalho $u.TrabLeve; $u.TrabLeve = $null
    switch ($f.Etapa) {
        'navegadores-ver' {
            if (-not $f.Ok) { $u.etapa.Text = $f.Erro; return }
            $u.Navs = @($f.Dados)
            foreach ($n in $u.Navs) {
                $c = $u.W.FindName("nav_$($n.Id)")
                $c.IsEnabled = ($n.Existe -and $n.Permitido)
                if (-not $c.IsEnabled) { $c.IsChecked = $false }
                $u.W.FindName("navtxt_$($n.Id)").Text = $(if (-not $n.Existe) { 'não encontrado neste usuário' } elseif (-not $n.Permitido) { 'desligado no config' } else { "$(if ($n.Perfis) { "$($n.Perfis) perfil(is)  •  " })$(Format-Tamanho $n.Bytes)$(if ($n.Abertos) { '  •  aberto agora' })" })
            }
        }
        'drivers-listar' {
            $u.barraDrv.IsIndeterminate = $false
            if (-not $f.Ok) { $u.statusDrv.Text = $f.Erro; return }
            $u.listaHw.ItemsSource = [ArrumaPC.App[]]@($f.Dados)
            $u.statusDrv.Text = 'Clique em "Procurar atualizações" para consultar o Windows Update.'
            $vistos = @{}
            foreach ($h in @($f.Dados | Where-Object { $_.Escopo -eq 'DISPLAY' })) {
                $s = Get-SiteDriver $h.Nome $h.Detalhe
                if (-not $s -or $vistos.ContainsKey($s.Nome)) { continue }
                $vistos[$s.Nome] = 1
                $b = New-Object Windows.Controls.Button
                $b.Style = $u.W.FindResource('BotaoFraco'); $b.Height = 30; $b.FontSize = 12; $b.Margin = '0,0,8,6'
                $b.Content = "Site de drivers da $($s.Nome)"; $b.Tag = $s.Url
                $b.Add_Click({ param($s, $e) Start-Process ([string]$s.Tag) })
                [void]$u.sitesGpu.Children.Add($b)
            }
        }
    }
    Update-Botoes
}

# ---------- limpeza intensa ----------
function Get-NavsMarcados {
    $u = $script:UI
    foreach ($n in $u.Navs) { $c = $u.W.FindName("nav_$($n.Id)"); if ($c.IsEnabled -and $c.IsChecked) { $n } }
}
function Request-Navegadores {
    $u = $script:UI
    $sel = @(Get-NavsMarcados)
    if (-not $sel.Count) { return }
    $b = [long]0; $t = @('Vai apagar para sempre, deste usuário:')
    foreach ($n in $sel) {
        $b += $n.Bytes
        $t += "• $($n.Nome)$(if ($n.Perfis) { ": $($n.Perfis) perfil(is)" }), $(Format-Tamanho $n.Bytes)"
        $t += @($n.Caminhos | ForEach-Object { "    $_" })
    }
    $t += ''; $t += 'Contas, senhas salvas, cookies, histórico e extensões. Os navegadores abertos serão fechados.'
    $u.NavIds = [string[]]@($sel | ForEach-Object { $_.Id })
    Show-Pergunta 'navegadores' "Você tem certeza? Vai limpar $($sel.Count) navegador(es)." (Format-Tamanho $b) ($t -join "`n") 'Sim' 'perigo' { Start-Extra 'navegadores-limpar' $script:UI.NavIds 'Limpando navegadores…' }
}

# ---------- manutenção ----------
function Request-Drivers {
    $u = $script:UI
    $sel = @($u.Drv | Where-Object { $_.Marcado -and $_.Pode })
    if (-not $sel.Count) { return }
    $u.DrvIds = [string[]]@($sel | ForEach-Object { $_.Id })
    Show-Pergunta 'drivers' "Instalar $($sel.Count) driver(s)?" '' ((@($sel | ForEach-Object { "• $($_.Nome)" }) + '' + 'A tela pode piscar e a rede pode cair por alguns segundos. Alguns drivers pedem para reiniciar o PC.') -join "`n") 'Instalar' '' { Start-Extra 'drivers-instalar' $script:UI.DrvIds 'Instalando drivers…' }
}

function Start-Extra([string]$Etapa, $Dados, [string]$Texto) {
    $u = $script:UI
    if (& $u.Ocupado) { return }
    $u.barra.Value = 0; $u.barra.IsIndeterminate = $true
    $u.barraDrv.Value = 0; $u.barraDrv.IsIndeterminate = $true
    $u.etapa.Text = $Texto; $u.statusDrv.Text = $Texto
    $u.Trab = Start-Trabalho $Etapa $Dados $null
    Update-Botoes
}

function Complete-Extra($F) {
    # Fim de uma ação da Limpeza Intensa ou da Manutenção
    $u = $script:UI
    if (-not $F.Ok) {
        $u.statusDrv.Text = $F.Erro
        Show-Aviso 'Não deu para continuar' '' $F.Erro
        Complete-Bandeja 'Arruma PC' $F.Erro $false
        return
    }
    $d = $F.Dados
    switch ($F.Etapa) {
        'navegadores-limpar' {
            $b = [long]0; foreach ($x in @($d)) { $b += $x.Bytes }
            $u.etapa.Text = 'Navegadores limpos.'
            Show-Aviso 'Navegadores limpos' "$(Format-Tamanho $b) liberados" ((@($d) | ForEach-Object { "$(if ($_.Ok) { '✔' } else { '⚠' }) $($_.Nome): $($_.Texto)" }) -join "`n")
            foreach ($n in $u.Navs) { $u.W.FindName("nav_$($n.Id)").IsChecked = $false }
            Start-Leve 'navegadores-ver'
            Complete-Bandeja 'Navegadores limpos' "$(Format-Tamanho $b) liberados." $false
        }
        'projetos-abrir' { $u.etapa.Text = 'Janela de projetos fechada.'; Complete-Bandeja 'Arruma PC' 'A janela de projetos foi fechada.' $false }
        'drivers-buscar' {
            $u.Drv = @($d)
            $u.listaDrv.ItemsSource = [ArrumaPC.App[]]@($d)
            $u.statusDrv.Text = $(if ($u.Drv.Count) { "$($u.Drv.Count) atualização(ões) encontrada(s). Marque o que quer instalar." } else { 'O Windows Update não tem drivers novos para este PC.' })
            $u.etapa.Text = $u.statusDrv.Text
            Complete-Bandeja 'Drivers' $u.statusDrv.Text $true
        }
        'drivers-instalar' {
            $u.statusDrv.Text = $d.texto; $u.etapa.Text = $d.texto
            $u.Drv = @(); $u.listaDrv.ItemsSource = $null
            Show-Aviso 'Drivers' '' $d.texto
            Complete-Bandeja 'Drivers' $d.texto $false
        }
        'reparo-rapido' {
            $u.etapa.Text = 'Reparo rápido terminado.'
            Show-Aviso 'Reparo rápido terminado' '' ((@($d) | ForEach-Object { "• $_" }) -join "`n")
            Complete-Bandeja 'Reparo rápido' 'Terminado.' $false
        }
        'reparo-profundo' {
            $u.etapa.Text = 'Reparo profundo terminado.'
            Show-Aviso $(if ($d.ok) { 'Reparo profundo terminado' } else { 'O reparo terminou com avisos' }) '' "$($d.texto)`n`nSe o problema continuar, reinicie o PC."
            Complete-Bandeja 'Reparo profundo' $d.texto $false
        }
        'atualizar-verificar' {
            if ($d.Nova -le $d.Atual) { $u.etapa.Text = 'O app está em dia.'; Show-Aviso 'Você já tem a versão mais nova' "$($d.Atual)" ''; Complete-Bandeja 'Arruma PC' 'O app está em dia.' $false }
            else {
                $u.etapa.Text = "Versão $($d.Nova) disponível."
                Show-Pergunta 'atualizar' "Atualizar da versão $($d.Atual) para a $($d.Nova)?" '' "O que mudou:`n`n$(if ($d.Notas) { $d.Notas } else { '(sem notas)' })" 'Atualizar' '' { Start-Extra 'atualizar-github' $null 'Atualizando…' }
                Complete-Bandeja 'Arruma PC' "Versão $($d.Nova) disponível. Clique para atualizar." $true
            }
        }
        { $_ -in 'atualizar-github', 'atualizar-arquivo' } {
            $u.etapa.Text = $d.Texto
            if ($d.Fechar) { $u.Forcar = $true; $u.W.Close(); return }        # o Atualizador espera o app fechar e reabre
            if ($d.Reabrir) {
                Show-Pergunta 'atualizar' $d.Texto '' 'Reabrir agora para usar a versão nova?' 'Reabrir' '' {
                    Start-Process -FilePath (Join-Path $script:PastaScript 'ArrumaPC.bat') -WindowStyle Hidden
                    if ($script:Unica) { try { $script:Unica.ReleaseMutex() } catch { } }
                    $script:UI.Forcar = $true; $script:UI.W.Close()
                }
            } else { Show-Aviso 'Atualização' '' $d.Texto }
            Complete-Bandeja 'Arruma PC' $d.Texto $false
        }
    }
}

# ---------- arrumação ----------
function Start-Etapa([string]$Etapa, $Plano) {
    $u = $script:UI
    if (& $u.Ocupado) { return }
    if ($Etapa -ne 'executar') {
        $u.Tarefas = @{}
        foreach ($t in $script:NomesTarefas.Keys) { $c = $u.W.FindName("chk_$t"); if ($c) { $u.Tarefas[$t] = [bool]$c.IsChecked } }
        $ligado = [bool]$u.W.FindName('chk_cachesFerramentas').IsChecked
        foreach ($k in $script:SubCaches.Keys) { $u.Tarefas[$k] = ($ligado -and [bool]$u.Caches[$k]) }
        if (@($u.Tarefas.Values | Where-Object { $_ }).Count -eq 0) { $u.etapa.Text = 'Ligue pelo menos uma tarefa.'; return }
        $u.Linhas.Clear()
    }
    $u.contador.Text = '0 KB limpos'
    $u.barra.Value = 0; $u.barra.IsIndeterminate = ($Etapa -ne 'executar')
    $u.etapa.Text = 'Começando…'
    $u.Trab = Start-Trabalho $Etapa $u.Tarefas $Plano
    Update-Botoes
}

function Update-Interface {
    $u = $script:UI
    $linhas = $u.Linhas.Count
    if ($linhas -ne $u.UltimaLinha) { $u.UltimaLinha = $linhas; $r = $u.log.Template.FindName('rolagem', $u.log); if ($r) { $r.ScrollToEnd() } }
    if (-not $u.Trab) { return }
    Read-Trabalho $u.Trab {
        param($m)
        $u = $script:UI
        switch ($m.Tipo) {
            'log'       { if ($u.Linhas.Count -ge 4000) { $u.Linhas.RemoveAt(0) }; $u.Linhas.Add($m.Texto) }
            'etapa'     { $u.etapa.Text = $m.Texto; if ($u.Trab.Etapa -like 'drivers-*') { $u.statusDrv.Text = $m.Texto }; Set-TextoBandeja $m.Texto }
            'progresso' {
                foreach ($b in $u.barra, $u.barraDrv) { $b.IsIndeterminate = $false; $b.Maximum = $m.Maximo; $b.Value = $m.Valor }
            }
            'contador'  { $u.contador.Text = "$(Format-Tamanho $m.Bytes) limpos" }
        }
    }
    if ($u.Linhas.Count -ge 4000) { $u.UltimaLinha = 0 }
    if (-not $u.Trab.Fim) { return }

    $f = $u.Trab.Fim; $cancelado = $u.Trab.Sinal.Cancelar
    Close-Trabalho $u.Trab
    $u.Trab = $null
    $u.barra.IsIndeterminate = $false; $u.barraDrv.IsIndeterminate = $false; $u.barraDrv.Value = 0
    if ($f.Etapa -notin 'simular', 'planejar', 'executar') { Update-Botoes; $u.barra.Value = 0; Complete-Extra $f; Update-Botoes; return }
    Update-Botoes
    if (-not $f.Ok) { Show-Aviso 'Não deu para continuar' '' $f.Erro; Complete-Bandeja 'Arruma PC' $f.Erro $false; return }
    if ($cancelado -and $f.Etapa -ne 'executar') { $u.etapa.Text = 'Cancelado. Nada foi alterado.'; Complete-Bandeja 'Arruma PC' 'Cancelado. Nada foi alterado.' $false; return }
    switch ($f.Etapa) {
        'simular' {
            $u.barra.Value = $u.barra.Maximum
            $u.etapa.Text = 'Simulação terminada: nada foi alterado.'
            $u.contador.Text = "limparia $(Format-Tamanho $f.Plano.BytesTotal)"
            Complete-Bandeja 'Simulação terminada' "Limparia $(Format-Tamanho $f.Plano.BytesTotal). Nada foi alterado." $false
        }
        'planejar' { Show-Confirmacao $f.Plano; Complete-Bandeja 'Falta confirmar' 'Clique para ver o que será limpo e confirmar.' $true }
        'executar' {
            $total = Format-Tamanho (Get-TotalLimpo $f.Resumo)
            $u.etapa.Text = 'Tudo pronto!'
            $u.contador.Text = "$total limpos"
            $t = @((Get-TextoResumo $f.Resumo) | Select-Object -Skip 1 | ForEach-Object { $_.Trim() })
            if ($f.Resumo.Avisos.Count) { $t += @($f.Resumo.Avisos | Select-Object -First 3 | ForEach-Object { "⚠ $_" }) }
            Show-Aviso $(if ($cancelado) { 'Parado no meio. Já foram limpos:' } else { "Pronto! Itens limpos: $($f.Resumo.Removidos)" }) $total ($t -join "`n")
            Complete-Bandeja 'PC arrumado!' "$total limpos, $($f.Resumo.Removidos) itens." $false
        }
    }
}

function Show-Confirmacao($Plano) {
    $u = $script:UI
    $u.Plano = $Plano
    $l = @()
    if ($u.Tarefas.cachesFerramentas) { $l += "Caches apagados de vez: $($Plano.CacheArquivos) arquivos ($(Format-Tamanho $Plano.CacheBytes))." }
    foreach ($k in $Plano.Extras.Keys) { $l += "$($script:NomesTarefas[$k]) (apagado de vez): $($Plano.Extras[$k].Arquivos) arquivos ($(Format-Tamanho $Plano.Extras[$k].Bytes))." }
    if ($u.Tarefas.temporarios) { $l += "Temporários apagados de vez: $($Plano.TempArquivos) arquivos ($(Format-Tamanho $Plano.TempBytes))." }
    if ($Plano.SisItens) { $l += "Parte do sistema: $($Plano.SisItens) itens ($(Format-Tamanho $Plano.SisBytes))." }
    if ($u.Tarefas.esvaziarLixeira) { $l += "Lixeira: $($Plano.LixeiraItens) itens antigos apagados de vez ($(Format-Tamanho $Plano.LixeiraBytes))." }
    if ($Plano.Mantidos) { $l += "$($Plano.Mantidos) projetos em uso ficam onde estão." }
    if (-not $l) { $l = @('A lista completa está no log, atrás desta janela.') }
    $titulo = if ($u.Cfg.UsarLixeira) { "Isso vai mover $($Plano.Itens.Count) itens ($(Format-Tamanho $Plano.BytesItens)) para a Lixeira. Continuar?" } else { "Isso vai APAGAR DE VEZ $($Plano.Itens.Count) itens ($(Format-Tamanho $Plano.BytesItens)). Continuar?" }
    $u.etapa.Text = 'Esperando sua confirmação.'
    Show-Pergunta 'limpeza' $titulo "≈ $(Format-Tamanho $Plano.BytesTotal)" ($l -join "`n") 'Continuar' '' { Start-Etapa 'executar' $script:UI.Plano }
}

# ---------- janelinha do /auto ----------
function Show-Auto {
    # Discreta, no canto inferior direito. Não rouba o foco de quem está usando o PC. Esc só esconde.
    $seg = 10
    $xaml = @"
<Window $($script:XmlNs) Title="Arruma PC" Width="360" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" Topmost="True" ShowActivated="False" ShowInTaskbar="False" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources><!--ESTILOS--></Window.Resources>
  <Border Background="{StaticResource Fundo}" CornerRadius="16" BorderBrush="{StaticResource Destaque}" BorderThickness="1" Padding="20,16" Margin="6">
    <StackPanel>
      <TextBlock x:Name="titulo" Text="Arrumando o PC… 🧹" FontSize="17" FontWeight="Bold" Foreground="{StaticResource Texto}"/>
      <TextBlock x:Name="contador" Text="0 KB limpos" FontSize="22" FontWeight="Bold" Foreground="{StaticResource Destaque}" Margin="0,4,0,0"/>
      <TextBlock x:Name="etapa" Text="Começando…" FontSize="12" Foreground="{StaticResource Suave}" Margin="0,4,0,10" TextTrimming="CharacterEllipsis"/>
      <ProgressBar x:Name="barra" IsIndeterminate="True"/>
    </StackPanel></Border>
</Window>
"@
    $w = New-Janela $xaml
    $script:UI = @{ W = $w; Trab = $null; Fechar = $null }
    foreach ($n in 'titulo', 'contador', 'etapa', 'barra') { $script:UI[$n] = $w.FindName($n) }
    $script:UI.Ocupado = { [bool]$script:UI.Trab }
    Initialize-Bandeja
    $w.Add_SizeChanged({
            $a = [Windows.SystemParameters]::WorkArea
            $script:UI.W.Left = $a.Right - $script:UI.W.ActualWidth - 8
            $script:UI.W.Top = $a.Bottom - $script:UI.W.ActualHeight - 8
        })
    try { $j = [IO.File]::ReadAllText((Join-Path $script:PastaScript 'config.json')) | ConvertFrom-Json; $seg = Get-Inteiro $j 'segundosResumoAuto' 10 1 600 } catch { }
    $script:UI.Segundos = $seg
    $script:UI.Trab = Start-Trabalho 'tudo' $null $null
    $rel = New-Object Windows.Threading.DispatcherTimer
    $rel.Interval = [TimeSpan]::FromMilliseconds(120)
    $rel.Add_Tick({
            $u = $script:UI
            Update-Bandeja
            if ($u.Fechar) { if ((Get-Date) -ge $u.Fechar -and $u.W.IsVisible) { $u.W.Close() }; return }
            if (-not $u.Trab) { return }
            Read-Trabalho $u.Trab {
                param($m)
                switch ($m.Tipo) {
                    'etapa'     { $script:UI.etapa.Text = $m.Texto; Set-TextoBandeja $m.Texto }
                    'progresso' { $script:UI.barra.IsIndeterminate = $false; $script:UI.barra.Maximum = $m.Maximo; $script:UI.barra.Value = $m.Valor }
                    'contador'  { $script:UI.contador.Text = "$(Format-Tamanho $m.Bytes) limpos" }
                }
            }
            if (-not $u.Trab.Fim) { return }
            $f = $u.Trab.Fim
            Close-Trabalho $u.Trab; $u.Trab = $null
            $u.barra.Visibility = 'Collapsed'
            $u.etapa.TextWrapping = 'Wrap'
            if ($f.Ok) {
                $r = $f.Resumo; $total = Format-Tamanho (Get-TotalLimpo $r)
                $u.titulo.Text = 'PC arrumado! ✨'
                $u.contador.Text = "$total limpos"
                $l = @((Get-TextoResumo $r) | Select-Object -Skip 1 | ForEach-Object { $_.Trim() })
                if ($r.Avisos.Count) { $l += "⚠ $($r.Avisos[0])" }
                $u.etapa.Text = $l -join "`n"
                Complete-Bandeja 'PC arrumado!' "$total limpos, $($r.Removidos) itens." $false
            } else {
                $u.titulo.Text = 'Não deu para arrumar'
                $u.contador.Visibility = 'Collapsed'
                $u.etapa.Text = $f.Erro
                Complete-Bandeja 'Não deu para arrumar' $f.Erro $false
            }
            $u.Fechar = (Get-Date).AddSeconds($u.Segundos)
        })
    $rel.Start()
    Invoke-Janela $w
    $rel.Stop()
}

# ---------- guia rápido (botão ?) ----------
function Get-SecoesGuia($Cfg) {
    # Título, texto e imagem (pasta ajuda\). Texto em português simples, para quem nunca usou.
    $tecla = $Cfg.TeclaDeAtalho
    return @(
        @{ T = '1. Como arrumar um PC'; I = '01-arrumar'
           X = "Ligue as opções que quiser nos cartões (o interruptor fica branco) e clique em Arrumar agora.`nNo cartão Caches, o botão Escolher define quais programas entram (Adobe, Gradle, Blender, Unreal).`nAntes de começar, o Arruma PC mostra um resumo do que vai limpar e pergunta se pode continuar." }
        @{ T = '2. Simular: veja antes, sem apagar nada'; I = '02-simular'
           X = "O botão Simular faz a lista de tudo o que seria limpo, sem mexer em nada. A lista aparece no quadro de baixo.`nNa primeira vez num PC, use sempre o Simular antes." }
        @{ T = '3. Vai para a Lixeira ou apaga de vez?'; I = '03-lixeira'
           X = "Área de Trabalho, Downloads, Documentos e projetos antigos vão para a Lixeira: dá para recuperar.`nCaches, temporários, Blender, Unreal e a Limpeza Intensa apagam de vez (os próprios programas recriam esses arquivos)." }
        @{ T = '4. Limpeza Intensa e Projetos no disco'; I = '04-intensa'
           X = "A aba vermelha da esquerda limpa as contas dos navegadores e procura projetos em todos os discos.`nTudo ali é definitivo, e sempre pergunta ""Você tem certeza?"" antes. Na busca de projetos, a lista aparece enquanto procura, e o botão de pasta abre o projeto no Explorer." }
        @{ T = '5. Atalho do teclado e Configurações'; I = '05-configuracoes'
           X = "$tecla abre o Arruma PC (ele só abre: nunca limpa sozinho).`nA engrenagem ⚙ abre as Configurações: prazos, atalhos da área de trabalho, wallpaper e o próprio atalho do teclado." }
        @{ T = '6. Deu problema?'; I = ''
           X = "• ""Tarefa do sistema: não instalada"": rode o Instalar.bat como administrador.`n• Algum item foi ""pulado"": o arquivo estava aberto. Feche o programa e tente de novo.`n• ""Não consegui falar com o GitHub"": a rede da escola pode bloquear. Use Atualizar app com um arquivo .zip.`n• Sumiu algo da área de trabalho? Olhe a Lixeira.`n• Unreal ou Blender não foram limpos? Eles precisam estar fechados.`n• O registro completo de cada arrumação fica na pasta logs do Arruma PC." }
    )
}

function Show-GuiaRapido {
    $u = $script:UI
    if (-not $u.conteudoAjuda.Children.Count) {
        foreach ($s in (Get-SecoesGuia $u.Cfg)) {
            $t = New-Object Windows.Controls.TextBlock
            $t.Text = $s.T; $t.FontSize = 15; $t.FontWeight = 'SemiBold'; $t.Foreground = [Windows.Media.Brushes]::White; $t.Margin = '0,6,0,3'
            [void]$u.conteudoAjuda.Children.Add($t)
            $x = New-Object Windows.Controls.TextBlock
            $x.Text = $s.X; $x.FontSize = 12.5; $x.TextWrapping = 'Wrap'; $x.LineHeight = 19; $x.Foreground = $u.W.FindResource('Suave'); $x.Margin = '0,0,0,6'
            [void]$u.conteudoAjuda.Children.Add($x)
            # Imagem é opcional: sem o arquivo, a seção fica só com o texto
            $arq = $(if ($s.I) { Join-Path $script:PastaScript "ajuda\$($s.I).png" } else { '' })
            if ($arq -and [IO.File]::Exists($arq)) {
                try {
                    $bi = New-Object Windows.Media.Imaging.BitmapImage
                    $bi.BeginInit(); $bi.UriSource = New-Object Uri($arq); $bi.CacheOption = 'OnLoad'; $bi.EndInit()
                    $img = New-Object Windows.Controls.Image
                    $img.Source = $bi; $img.Stretch = 'Uniform'; $img.MaxHeight = 230; $img.HorizontalAlignment = 'Left'
                    $b = New-Object Windows.Controls.Border
                    $b.Child = $img; $b.BorderBrush = $u.W.FindResource('Borda'); $b.BorderThickness = 1; $b.CornerRadius = 10; $b.Padding = 4; $b.Margin = '0,2,0,12'; $b.HorizontalAlignment = 'Left'
                    [void]$u.conteudoAjuda.Children.Add($b)
                } catch { }
            }
        }
    }
    $u.painelAjuda.Visibility = 'Visible'
}

# ---------- cartão único dos caches (Adobe, Gradle, Blender e Unreal) ----------
# Por dentro continuam sendo tarefas separadas (log, resumo, /auto). Na tela, um cartão só + "Escolher".
$script:SubCaches = [ordered]@{ cachesFerramentas = 'Adobe e Gradle'; cachesBlender = 'Blender'; lixoUnreal = 'Unreal'; cacheUnreal = 'shaders da Unreal' }
$script:SubCachesPadrao = @{ cachesFerramentas = $true; cachesBlender = $true; lixoUnreal = $true; cacheUnreal = $false }

function Get-XamlCartaoCaches {
    return @"
<CheckBox x:Name="chk_cachesFerramentas" Style="{StaticResource Chave}" Margin="0,0,6,6"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="28"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
  <TextBlock Text="📦" FontSize="17" VerticalAlignment="Center" Foreground="{StaticResource Destaque}" FontFamily="Segoe UI Emoji"/>
  <StackPanel Grid.Column="1"><TextBlock Text="Caches" FontSize="13" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
  <TextBlock x:Name="descCaches" FontSize="11" Foreground="{StaticResource Suave}" TextTrimming="CharacterEllipsis"/></StackPanel>
  <Button x:Name="escolherCaches" Grid.Column="2" Style="{StaticResource BotaoFraco}" Height="24" FontSize="11" Margin="6,0,0,0" Padding="0" Content="Escolher" ToolTip="Escolher quais caches limpar"/></Grid></CheckBox>
"@
}
function Get-XamlSubCache([string]$Id, [string]$Titulo, [string]$Descricao) {
    return @"
<CheckBox x:Name="sub_$Id" Style="{StaticResource Chave}" Margin="0,0,0,6"><StackPanel><TextBlock Text="$Titulo" FontSize="13" FontWeight="SemiBold"/>
  <TextBlock Text="$Descricao" FontSize="11" Foreground="{StaticResource Suave}" TextWrapping="Wrap"/></StackPanel></CheckBox>
"@
}
function Initialize-CartaoCaches($Cfg) {
    # Se o config liga algum cache no /auto, a escolha começa igual ao config; senão, o padrão (shaders da Unreal desligado)
    $u = $script:UI
    $algum = @($script:SubCaches.Keys | Where-Object { $Cfg.TarefasAuto[$_] }).Count -gt 0
    $u.Caches = @{}
    foreach ($k in $script:SubCaches.Keys) {
        $u.Caches[$k] = $(if ($algum) { [bool]$Cfg.TarefasAuto[$k] } else { $script:SubCachesPadrao[$k] })
        $u.W.FindName("sub_$k").IsChecked = $u.Caches[$k]
    }
    $u.W.FindName('chk_cachesFerramentas').IsChecked = $algum
    Update-CartaoCaches
}
function Update-CartaoCaches {
    $u = $script:UI
    foreach ($k in $script:SubCaches.Keys) { $u.Caches[$k] = [bool]$u.W.FindName("sub_$k").IsChecked }
    $nomes = @($script:SubCaches.Keys | Where-Object { $u.Caches[$_] } | ForEach-Object { $script:SubCaches[$_] })
    $u.descCaches.Text = $(if (-not $nomes.Count) { 'Nenhum escolhido.' } elseif ($nomes.Count -eq 1) { "$($nomes[0])." } else { (($nomes[0..($nomes.Count - 2)]) -join ', ') + " e $($nomes[-1])." })
    $u.descCaches.ToolTip = $u.descCaches.Text
}
