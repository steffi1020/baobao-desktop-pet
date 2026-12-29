# Jam stains only the pet's illustrated keys. Existing typing effects keep using the same keycaps.
$script:jamDirty=@{}
$script:jamCloth=$null
$script:jamHeld=$false
$script:jamFall=$null
$script:jamLast=$null
$script:jamSpark=$null
function Sync-BaobaoJamMenu {
    $dirty=$script:jamDirty.Count -gt 0
    if($trayClean){$trayClean.Available=$dirty}
    if($petClean){$petClean.Visibility=if($dirty){'Visible'}else{'Collapsed'}}
}
function New-JamPawPrint([bool]$mirror) {
    $mark=[Windows.Controls.Canvas]::new()
    $mark.Width=10;$mark.Height=8
    $mark.HorizontalAlignment='Center';$mark.VerticalAlignment='Center';$mark.IsHitTestVisible=$false
    foreach($piece in @(@(2.5,3.2,5.4,4.0),@(0,2.2,2.3,2.6),@(2.5,.2,2.2,2.5),@(5.1,0,2.2,2.6),@(7.5,1.8,2.3,2.7))){
        $dot=[Windows.Shapes.Ellipse]::new();$dot.Width=$piece[2];$dot.Height=$piece[3]
        $dot.Fill='#FFE691A0'
        [Windows.Controls.Canvas]::SetLeft($dot,$piece[0]);[Windows.Controls.Canvas]::SetTop($dot,$piece[1])
        [void]$mark.Children.Add($dot)
    }
    $mark.RenderTransformOrigin=[Windows.Point]::new(.5,.5)
    $mark.RenderTransform=[Windows.Media.RotateTransform]::new($(if($mirror){23}else{-21}))
    return $mark
}
function Add-BaobaoJamStains {
    foreach($i in @(1,3,7,10,12,14,16,20,23,25)){
        if(-not $script:jamDirty.ContainsKey($i)){
            $script:jamDirty[$i]=$true
            $keys.Children[$i].Child=New-JamPawPrint (($i % 2) -eq 0)
        }
    }
    Sync-BaobaoJamMenu
}
function Invoke-JamDrop([Windows.Point]$snackCenter,[Windows.Point]$pointer) {
    if(-not $script:exp -or $script:exp.ProductId -ne 'jam' -or $script:exp.Stage -ne 'done'){return}
    if(-not ((Test-BaobaoMouth $snackCenter) -or (Test-BaobaoMouth $pointer))){return}
    Stop-BaobaoExperiment
    Add-BaobaoJamStains
    $script:snackUntil=$watch.ElapsedMilliseconds+990
    $snackHeart.Opacity=1
}
function Get-JamStrokeDistance([Windows.Point]$a,[Windows.Point]$b,[Windows.Point]$p) {
    $dx=$b.X-$a.X;$dy=$b.Y-$a.Y
    $denom=$dx*$dx+$dy*$dy
    $t=0.0
    if($denom -gt 0.001){$t=Limit-Exp ((($p.X-$a.X)*$dx+($p.Y-$a.Y)*$dy)/$denom) 0 1}
    $u=$a.X+$dx*$t-$p.X;$v=$a.Y+$dy*$t-$p.Y
    return [Math]::Sqrt($u*$u+$v*$v)
}
function Wipe-BaobaoJam([Windows.Point]$from,[Windows.Point]$to) {
    if($script:jamDirty.Count -eq 0){return}
    foreach($i in @($script:jamDirty.Keys)){
        $key=$keys.Children[$i]
        if($key.ActualWidth -le 0 -or $key.ActualHeight -le 0){continue}
        $center=$key.TranslatePoint([Windows.Point]::new(($key.ActualWidth*.5),($key.ActualHeight*.5)),$keys)
        if((Get-JamStrokeDistance $from $to $center) -le 7.7){
            $key.Child=$null
            $script:jamDirty.Remove($i)
        }
    }
    if($script:jamDirty.Count -eq 0){
        Close-JamCloth
        Sync-BaobaoJamMenu
        $script:snackUntil=$watch.ElapsedMilliseconds+830
        $snackHeart.Opacity=1
        Show-JamCleanSpark
    }
}
function Show-JamCleanSpark {
    if($script:jamSpark){Close-ExpOverlay $script:jamSpark.Win}
    $spark=New-ExpOverlay 78 44
    $note=[Windows.Controls.TextBlock]::new()
    $note.Text='✦ ✧ ✦';$note.Foreground='#FFF2BB61';$note.FontSize=21
    $note.FontWeight='Bold';$note.HorizontalAlignment='Center';$note.VerticalAlignment='Center'
    $spark.Content=$note;$spark.IsHitTestVisible=$false
    $p=Get-ExpScreenPoint $keys ([Windows.Point]::new(($keys.ActualWidth*.5),-21))
    Move-ExpOverlay $spark $p.X $p.Y
    Open-ExpOverlay $spark
    $script:jamSpark=@{Win=$spark;Born=$watch.ElapsedMilliseconds;Top=$spark.Top}
}
function Close-JamCloth {
    $cloth=$script:jamCloth
    $script:jamCloth=$null
    $script:jamHeld=$false;$script:jamFall=$null;$script:jamLast=$null
    if($cloth){
        $cloth.ReleaseMouseCapture()
        Close-ExpOverlay $cloth
    }
}
function Move-JamClothWithMouse {
    $cloth=$script:jamCloth
    if(-not $cloth -or -not $script:jamHeld){return}
    $cursor=[Windows.Forms.Cursor]::Position
    $raw=[Windows.Point]::new($cursor.X,$cursor.Y)
    $source=[Windows.PresentationSource]::FromVisual($window)
    if(-not $source -or -not $source.CompositionTarget){return}
    $where=$source.CompositionTarget.TransformFromDevice.Transform($raw)
    Move-ExpOverlay $cloth $where.X $where.Y
    $p=$keys.PointFromScreen($raw)
    $a=if($null -eq $script:jamLast){$p}else{$script:jamLast}
    $script:jamLast=$p
    Wipe-BaobaoJam $a $p
}
function Show-BaobaoJamCloth {
    if($script:jamDirty.Count -eq 0 -or $script:split -or ($script:exp -and $script:exp.Stage -eq 'roll')){return}
    if($script:jamHeld){return}
    Close-JamCloth
    $cloth=New-ExpOverlay 43 36
    [xml]$clothXaml='
<Viewbox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="43" Height="36">
 <Canvas Width="48" Height="37">
  <Path Fill="#FFF2D4A7" Stroke="#FF896E5F" StrokeThickness="2.1" StrokeLineJoin="Round" Data="M 6,10 L 34,4 Q 36,4 38,7 L 44,25 Q 45,28 41,30 L 14,34 Q 11,34 9,31 L 4,15 Q 3,12 6,10 Z"/>
  <Path Fill="#FFACCEC4" Stroke="#FF896E5F" StrokeThickness="1.2" StrokeLineJoin="Round" Data="M 9,14 L 35,8 L 39,18 L 12,25 Z"/>
  <Path Stroke="#FFFDF0D2" StrokeThickness="1.7" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M 14,15 L 31,11 M 16,20 L 33,16"/>
 </Canvas>
</Viewbox>
'
    $reader=[Xml.XmlNodeReader]::new($clothXaml)
    try{$cloth.Content=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    $cloth.Cursor=[Windows.Input.Cursors]::Hand
    $cloth.Content.ToolTip='按住左鍵，拖過有爪印的鍵；右鍵收起抹布。'
    $cloth.add_MouseLeftButtonDown({
        param($sender,$ev)
        $ev.Handled=$true
        $script:jamFall=$null;$script:jamLast=$null
        $script:jamHeld=$sender.CaptureMouse()
        if($script:jamHeld){Move-JamClothWithMouse}
    })
    $cloth.add_MouseMove({if($script:jamHeld){Move-JamClothWithMouse}})
    $cloth.add_MouseLeftButtonUp({
        param($sender,$ev)
        if($script:jamHeld){Move-JamClothWithMouse}
        $script:jamHeld=$false;$script:jamLast=$null
        if($script:jamCloth){$sender.ReleaseMouseCapture()}
        $ev.Handled=$true
    })
    $cloth.add_LostMouseCapture({$script:jamHeld=$false;$script:jamLast=$null})
    $cloth.add_MouseRightButtonUp({param($sender,$ev);$ev.Handled=$true;Close-JamCloth})
    $area=Get-ExpArea
    $p=Get-ExpScreenPoint $keys ([Windows.Point]::new(($keys.ActualWidth*.5),($keys.ActualHeight*.5)))
    $side=if($p.X+104 -lt $area.Right-26){1}else{-1}
    $cx=Limit-Exp ($p.X+$side*107) ($area.Left+25) ($area.Right-25)
    $dest=Limit-Exp ($p.Y+7) ($area.Top+20) ($area.Bottom-20)
    $start=Limit-Exp ($dest-64) ($area.Top+20) ($area.Bottom-20)
    Move-ExpOverlay $cloth $cx $start
    $script:jamCloth=$cloth
    $script:jamFall=@{X=$cx;Start=$start;To=$dest;Born=$watch.ElapsedMilliseconds}
    Open-ExpOverlay $cloth
}
function Update-BaobaoJam([double]$now) {
    if($script:jamCloth -and $script:jamFall){
        $f=$script:jamFall;$t=Limit-Exp (($now-$f.Born)/380) 0 1
        Move-ExpOverlay $script:jamCloth $f.X ($f.Start+($f.To-$f.Start)*$t*$t)
        if($t -ge 1){$script:jamFall=$null}
    }
    if($script:jamSpark){
        $e=$script:jamSpark;$t=Limit-Exp (($now-$e.Born)/640) 0 1
        $e.Win.Top=$e.Top-15*$t;$e.Win.Opacity=1-$t
        if($t -ge 1){Close-ExpOverlay $e.Win;$script:jamSpark=$null}
    }
}
function Stop-BaobaoJam {
    Close-JamCloth
    if($script:jamSpark){Close-ExpOverlay $script:jamSpark.Win;$script:jamSpark=$null}
}
