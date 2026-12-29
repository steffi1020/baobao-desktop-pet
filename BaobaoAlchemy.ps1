# Dot-sourced by Baobao.ps1 on the WPF UI thread.
$script:lab = $null
$script:labBatch = @()
$script:labWalkReady = $false
$script:labFormat = 'Baobao.AlchemyIngredient.v1'
$script:labNames = @{ star='✦ 星砂'; milk='🥛 牛奶'; berry='🍓 草莓'; petal='🌼 陽華花瓣' }
$script:labRecipes = [ordered]@{
    'milk+star'  = @('星星布丁','金色的小布丁抖了兩下。貝貝豹假裝沒在看。')
    'berry+milk' = @('逃跑草莓蛋糕','糟糕，蛋糕長腿了！放到桌上，抓住它再餵貝貝豹。')
    'petal+star' = @('瓶裝陽華','瓶子裡亮起一朵小陽華，連貝貝豹的鬍鬚都照亮了。')
    'berry+petal'= @('陽華果醬','金色的果醬裡浮出一顆草莓星星。')
}
$script:labBookPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'BaobaoTypingPet\alchemy-notebook.txt'
$script:labKnown = @{}

function Get-BaobaoRecipeKey([string[]]$Items) {
    if ($Items.Count -ne 2) { return '' }
    return (($Items | Sort-Object) -join '+')
}
function Read-BaobaoNotebook {
    $script:labKnown = @{}
    try {
        if ([IO.File]::Exists($script:labBookPath)) {
            foreach ($line in [IO.File]::ReadAllLines($script:labBookPath)) {
                if ($script:labRecipes.Contains($line)) { $script:labKnown[$line] = $true }
            }
        }
    } catch { }
}
function Save-BaobaoNotebook {
    $tempBook = $null
    try {
        $folder = [IO.Path]::GetDirectoryName($script:labBookPath)
        [void][IO.Directory]::CreateDirectory($folder)
        $tempBook = Join-Path $folder ('notebook-' + [Guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllLines($tempBook, [string[]]@($script:labKnown.Keys | Sort-Object))
        if ([IO.File]::Exists($script:labBookPath)) {
            [IO.File]::Replace($tempBook, $script:labBookPath, [NullString]::Value)
        } else { [IO.File]::Move($tempBook, $script:labBookPath) }
        return $true
    } catch { return $false }
    finally {
        if ($tempBook -and [IO.File]::Exists($tempBook)) {
            try { [IO.File]::Delete($tempBook) } catch { }
        }
    }
}
function Update-BaobaoNotebook {
    $list = $script:lab.FindName('BookList')
    $list.Items.Clear()
    foreach ($key in $script:labRecipes.Keys) {
        if ($script:labKnown.ContainsKey($key)) {
            $row = [Windows.Controls.ListBoxItem]::new()
            $row.Tag = $key
            $labels = @($key.Split('+') | ForEach-Object { $script:labNames[$_] })
            $row.Content = ('{0}  ·  {1}' -f $script:labRecipes[$key][0], ($labels -join ' ＋ '))
            $row.Padding = '8,8'
            [void]$list.Items.Add($row)
        }
    }
    $script:lab.FindName('BookCount').Text = "已發現 $($list.Items.Count) / $($script:labRecipes.Count) 道配方"
    $script:lab.FindName('Refill').IsEnabled = $false
}
function Update-BaobaoPot {
    $labels = @($script:labBatch | ForEach-Object { $script:labNames[$_] })
    $script:lab.FindName('PotText').Text = if ($labels.Count) { $labels -join ' ＋ ' } else { '把材料拖到這裡' }
    $script:lab.FindName('Mix').IsEnabled = ($labels.Count -eq 2)
    $script:lab.FindName('Empty').IsEnabled = ($labels.Count -gt 0)
}
function Add-BaobaoIngredient([string]$Id) {
    if (-not $script:labNames.ContainsKey($Id) -or $script:labBatch.Count -ge 2 -or $script:labWalkReady) { return }
    $script:labBatch += $Id
    Update-BaobaoPot
    $script:lab.FindName('Result').Text = if ($script:labBatch.Count -eq 2) { '兩樣材料都到齊了，開火吧！' } else { '再加一樣材料。' }
}
function Invoke-BaobaoMix {
    if ($script:labBatch.Count -ne 2) { return }
    $key = Get-BaobaoRecipeKey $script:labBatch
    $script:labBatch = @()
    Update-BaobaoPot
    $result = $script:lab.FindName('Result')
    $pot = $script:lab.FindName('Pot')
    $flash = [Windows.Media.Animation.DoubleAnimation]::new(0.38,1.0,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(620)))
    $pot.BeginAnimation([Windows.UIElement]::OpacityProperty,$flash)
    if (-not $script:labRecipes.Contains($key)) {
        $result.Text = '噗！鍋子冒出一臉煙。貝貝豹：（默默把臉擦乾淨）'
        return
    }
    $isNew = -not $script:labKnown.ContainsKey($key)
    $script:labKnown[$key] = $true
    $saved = Save-BaobaoNotebook
    Update-BaobaoNotebook
    $recipe = $script:labRecipes[$key]
    $result.Text = "$($recipe[0])！$($recipe[1])"
    if (-not $saved) { $result.Text += '（筆記目前只能保留到關閉桌寵為止。）' }
    elseif ($isNew) { $result.Text += ' 已記進小筆記。' }
    if ($key -eq 'berry+milk') {
        $script:labWalkReady = $true
        $script:lab.FindName('ReleaseCake').Visibility = 'Visible'
    }
}

function New-BaobaoLab {
    [xml]$xml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="貝貝豹的鍊金小屋" Width="436" SizeToContent="Height" ResizeMode="NoResize"
 ShowInTaskbar="False" WindowStartupLocation="CenterOwner" Background="#FFF6E5" Foreground="#473326"
 FontFamily="Microsoft JhengHei UI" FontSize="14">
 <Window.Resources>
   <Style TargetType="Button"><Setter Property="Padding" Value="12,8"/><Setter Property="Margin" Value="3"/>
   <Setter Property="Background" Value="#FFFFF9ED"/><Setter Property="BorderBrush" Value="#FFD9C7A8"/>
   <Setter Property="Foreground" Value="#FF4B3729"/><Setter Property="Cursor" Value="Hand"/></Style>
   <Style TargetType="TabItem"><Setter Property="Padding" Value="14,7"/></Style>
 </Window.Resources>
 <StackPanel Margin="18,13,18,16">
   <TextBlock Text="✦  貝貝豹的鍊金小屋" FontSize="23" FontWeight="Bold" Margin="1,0,0,9"/>
   <TabControl x:Name="Tabs" Background="#FFFFFBF2" BorderBrush="#FFE4D5B8">
    <TabItem Header="鍊金小鍋">
     <StackPanel Margin="12">
      <TextBlock Text="拖兩樣材料進鍋（也可以直接點材料）" Margin="2,0,0,5"/>
      <UniformGrid Rows="2" Columns="2">
       <Button x:Name="Star" Content="✦ 星砂" Tag="star"/>
       <Button x:Name="Milk" Content="🥛 牛奶" Tag="milk"/>
       <Button x:Name="Berry" Content="🍓 草莓" Tag="berry"/>
       <Button x:Name="Petal" Content="🌼 陽華花瓣" Tag="petal"/>
      </UniformGrid>
      <Border x:Name="Pot" AllowDrop="True" Background="#FFECE2F3" BorderBrush="#FFBAA1C7" BorderThickness="1"
              CornerRadius="14" Margin="3,9,3,4" Padding="10">
       <StackPanel>
        <TextBlock Text="♨" FontSize="27" Foreground="#FF78548A" HorizontalAlignment="Center"/>
        <TextBlock x:Name="PotText" Text="把材料拖到這裡" TextAlignment="Center" FontWeight="Bold"/>
       </StackPanel>
      </Border>
      <UniformGrid Rows="1" Columns="2">
        <Button x:Name="Empty" Content="清空"/>
        <Button x:Name="Mix" Content="✦ 開始鍊金" Background="#FFFFD88A"/>
      </UniformGrid>
      <TextBlock x:Name="Result" Text="提示：星砂加牛奶，可能會有好事發生。" TextWrapping="Wrap" MinHeight="45" Margin="4,5,4,0"/>
      <Button x:Name="ReleaseCake" Content="🍰 把逃跑蛋糕放到桌上" Background="#FFF5CED5" Visibility="Collapsed"/>
     </StackPanel>
    </TabItem>
    <TabItem Header="配方小筆記">
     <StackPanel Margin="12">
      <TextBlock x:Name="BookCount" FontWeight="Bold" Margin="3,0,0,8"/>
      <ListBox x:Name="BookList" Height="190" Background="#FFFCF3DF" BorderThickness="0"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
      <Button x:Name="Refill" Content="照這個配方放材料" Margin="0,8,0,2"/>
     </StackPanel>
    </TabItem>
   </TabControl>
 </StackPanel>
</Window>
'@
    $r = [Xml.XmlNodeReader]::new($xml)
    try { $panel = [Windows.Markup.XamlReader]::Load($r) } finally { $r.Dispose() }
    foreach ($name in @('Star','Milk','Berry','Petal')) {
        $btn = $panel.FindName($name)
        $btn.add_PreviewMouseLeftButtonDown({
            param($sender,$ev)
            $script:labDragStart = $ev.GetPosition($sender)
        })
        $btn.add_PreviewMouseMove({
            param($sender,$ev)
            if ($ev.LeftButton -ne 'Pressed' -or $null -eq $script:labDragStart) { return }
            $p = $ev.GetPosition($sender)
            if ([Math]::Abs($p.X-$script:labDragStart.X) -lt 5 -and [Math]::Abs($p.Y-$script:labDragStart.Y) -lt 5) { return }
            $script:labDragStart = $null
            $ev.Handled = $true
            $data = [Windows.DataObject]::new($script:labFormat, [string]$sender.Tag)
            [void][Windows.DragDrop]::DoDragDrop($sender,$data,[Windows.DragDropEffects]::Copy)
        })
        $btn.add_Click({ param($sender,$ev) $script:labDragStart = $null; Add-BaobaoIngredient $sender.Tag })
    }
    $panel.FindName('Pot').add_DragOver({
        param($sender,$ev)
        $ev.Effects = if ($script:labBatch.Count -lt 2 -and -not $script:labWalkReady -and $ev.Data.GetDataPresent($script:labFormat,$false)) { 'Copy' } else { 'None' }
        $ev.Handled = $true
    })
    $panel.FindName('Pot').add_Drop({
        param($sender,$ev)
        if ($ev.Data.GetDataPresent($script:labFormat,$false)) { Add-BaobaoIngredient ([string]$ev.Data.GetData($script:labFormat,$false)) }
        $ev.Handled = $true
    })
    $panel.FindName('Mix').add_Click({ Invoke-BaobaoMix })
    $panel.FindName('Empty').add_Click({
        $script:labBatch = @()
        Update-BaobaoPot
        $script:lab.FindName('Result').Text = '鍋子清乾淨了，可以再試一次。'
    })
    $panel.FindName('BookList').add_SelectionChanged({
        param($sender,$ev)
        $script:lab.FindName('Refill').IsEnabled = ($null -ne $sender.SelectedItem -and -not $script:labWalkReady)
    })
    $panel.FindName('Refill').add_Click({
        $item = $script:lab.FindName('BookList').SelectedItem
        if ($null -eq $item -or $script:labWalkReady) { return }
        $script:labBatch = @($item.Tag.Split('+'))
        Update-BaobaoPot
        $script:lab.FindName('Result').Text = '材料都幫你放好了，再鍊一次吧。'
        $script:lab.FindName('Tabs').SelectedIndex = 0
    })
    $panel.FindName('ReleaseCake').add_Click({
        $script:lab.Close()
        Show-BaobaoCake -Walking
    })
    return $panel
}

function Show-BaobaoLab {
    if ($null -ne $script:lab) { [void]$script:lab.Activate(); return }
    $script:labBatch = @()
    $script:labDragStart = $null
    $script:labWalkReady = $false
    $script:lab = New-BaobaoLab
    $script:lab.Owner = $window
    $script:lab.add_Closed({ $script:lab = $null })
    Update-BaobaoNotebook
    Update-BaobaoPot
    $script:lab.Show()
}
