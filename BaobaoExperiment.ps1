# Desktop experiment: no dialog; only small overlays around the pet.
$script:exp = $null
$script:expProps = @{}
$script:expIds = @('star','milk','berry','petal')
$script:expLabels = @{ star='星砂'; milk='牛奶'; berry='草莓'; petal='陽華花瓣' }
$script:expPairs = @('milk+star','berry+milk','petal+star','berry+petal','milk+petal','berry+star')
$script:expOutputs = @{
    'milk+star'=@('pudding','星星布丁')
    'berry+milk'=@('walkcake','逃跑草莓蛋糕')
    'petal+star'=@('bottle','瓶裝陽華')
    'berry+petal'=@('jam','陽華果醬')
}

function Get-ExpArc([double]$t,[Windows.Point]$a,[Windows.Point]$b,[double]$height) {
    return [Windows.Point]::new(($a.X+($b.X-$a.X)*$t),($a.Y+($b.Y-$a.Y)*$t-4*$height*$t*(1-$t)))
}
function Limit-Exp([double]$v,[double]$a,[double]$b) {
    return [Math]::Max($a,[Math]::Min($b,$v))
}
function Get-ExpRoll([double]$t,[Windows.Point]$anchor,[Windows.Rect]$area) {
    $points=@(
        $anchor,
        [Windows.Point]::new(($area.Left+$area.Width*.16),($area.Top+$area.Height*.34)),
        [Windows.Point]::new(($area.Left+$area.Width*.82),($area.Top+$area.Height*.69)),
        [Windows.Point]::new(($area.Left+$area.Width*.23),($area.Top+$area.Height*.83)),
        $anchor
    )
    $times=@(0.0,.29,.54,.76,1.0)
    $t=Limit-Exp $t 0 1
    if($t -ge 1){ return @($anchor,0.0) }
    $i=0
    while($t -gt $times[$i+1]){$i++}
    $local=($t-$times[$i])/($times[$i+1]-$times[$i])
    if($i -eq 3){$local=1-[Math]::Pow(1-$local,2)}
    $heights=@(124,62,33,13)
    $p=Get-ExpArc $local $points[$i] $points[$i+1] $heights[$i]
    $nx=Limit-Exp $p.X ([Math]::Min($anchor.X,$area.Left+117)) ([Math]::Max($anchor.X,$area.Right-117))
    $ny=Limit-Exp $p.Y ([Math]::Min($anchor.Y,$area.Top+115)) ([Math]::Max($anchor.Y,$area.Bottom-115))
    $p=[Windows.Point]::new($nx,$ny)
    return @($p,(1440*$t))
}

function Get-ExpArea {
    $src=[Windows.PresentationSource]::FromVisual($window)
    if($src -and $src.CompositionTarget){
        $monitor=[Windows.Forms.Screen]::FromHandle($src.Handle).WorkingArea
        $transform=$src.CompositionTarget.TransformFromDevice
        $a=$transform.Transform([Windows.Point]::new($monitor.Left,$monitor.Top))
        $b=$transform.Transform([Windows.Point]::new($monitor.Right,$monitor.Bottom))
        return [Windows.Rect]::new($a,$b)
    }
    return [Windows.SystemParameters]::WorkArea
}
function Get-ExpScreenPoint($element,[Windows.Point]$local) {
    $src=[Windows.PresentationSource]::FromVisual($element)
    if($src -and $src.CompositionTarget){
        return $src.CompositionTarget.TransformFromDevice.Transform($element.PointToScreen($local))
    }
    return [Windows.Point]::new(($window.Left+$local.X),($window.Top+$local.Y))
}
function New-ExpOverlay([double]$w,[double]$h) {
    $o=[Windows.Window]::new()
    $o.WindowStyle='None'
    $o.AllowsTransparency=$true
    $o.Background=[Windows.Media.Brushes]::Transparent
    $o.ResizeMode='NoResize'
    $o.ShowInTaskbar=$false
    $o.ShowActivated=$false
    $o.Topmost=$true
    $o.Focusable=$false
    $o.WindowStartupLocation='Manual'
    $o.Width=$w; $o.Height=$h
    if($window.IsVisible){$o.Owner=$window}
    return $o
}
function Move-ExpOverlay($o,[double]$x,[double]$y) {
    $o.Left=$x-$o.Width*.5; $o.Top=$y-$o.Height*.5
}
function Get-ExpSprite([string]$id) {
    if(-not $script:expProps.ContainsKey($id)){
        $path=Join-Path $PSScriptRoot ('experiment\'+$id+'.png')
        $bmp=[Windows.Media.Imaging.BitmapImage]::new()
        $bmp.BeginInit();$bmp.CacheOption='OnLoad';$bmp.UriSource=[Uri]::new($path);$bmp.EndInit();$bmp.Freeze()
        $script:expProps[$id]=$bmp
    }
    return $script:expProps[$id]
}
function New-ExpImage([string]$id,[double]$w,[double]$h) {
    $art=[Windows.Controls.Image]::new()
    $art.Width=$w;$art.Height=$h
    $art.Source=Get-ExpSprite $id
    $art.Stretch='Uniform'
    return $art
}
function Open-ExpOverlay($o) { $o.Show() }
function Close-ExpOverlay($o) {
    if($o -and $o.IsVisible){$o.Close()}
}
function Set-ExpBubble([string]$line) {
    if($script:exp){$script:exp.BubbleText.Text=$line}
}
function Stop-BaobaoExperiment {
    $e=$script:exp
    if(-not $e){return}
    $script:exp=$null
    if($e.OldVisibility){
        for($i=0;$i -lt $e.HiddenParts.Count;$i++){$e.HiddenParts[$i].Visibility=$e.OldVisibility[$i]}
        $window.IsHitTestVisible=$true
    }
    if($e.PawMove){$e.Paw.RenderTransform=$e.PawOld}
    foreach($o in @($e.Pot,$e.Bubble,$e.Fly,$e.Effect,$e.Roll,$e.Product)){Close-ExpOverlay $o}
    foreach($o in $e.Slots.Values){Close-ExpOverlay $o}
}
function Get-ExpLayout($e) {
    $a=Get-ExpArea
    $center=Get-ExpScreenPoint $artElement ([Windows.Point]::new(126.75,84.5))
    $side=if($a.Right-$center.X -gt $center.X-$a.Left){1}else{-1}
    $px=Limit-Exp ($center.X+($side*207)) ($a.Left+62) ($a.Right-62)
    $py=Limit-Exp ($center.Y+32) ($a.Top+120) ($a.Bottom-58)
    $e.Area=$a; $e.Side=$side
    $e.Anchor=$center
    $e.PotPoint=[Windows.Point]::new($px,$py)
    $e.Paw=if($side -gt 0){$right}else{$left}
    Move-ExpOverlay $e.Pot $px $py
    Move-ExpOverlay $e.Bubble (Limit-Exp $center.X ($a.Left+130) ($a.Right-130)) (Limit-Exp ($center.Y-79) ($a.Top+27) ($a.Bottom-27))
    $rowY=Limit-Exp ($py-91) ($a.Top+30) ($a.Bottom-30)
    $rowX=Limit-Exp $px ($a.Left+116) ($a.Right-116)
    for($i=0;$i -lt 4;$i++){Move-ExpOverlay $e.Slots[$script:expIds[$i]] ($rowX+($i-1.5)*52) $rowY}
}
function Show-BaobaoExperiment {
    Stop-BaobaoEdgeChase
    Stop-BaobaoSplit
    if($script:exp -and $script:exp.Stage -eq 'roll'){return}
    Stop-BaobaoExperiment
    $e=@{Stage='ready'; Slots=@{}; Given=@(); LastLeft=[double]::NaN; LastTop=[double]::NaN}
    $script:exp=$e
    try{
        $pair=$script:expPairs | Where-Object { $_ -ne $script:lastExpPair } | Get-Random
        $script:lastExpPair=$pair
        $e.Wanted=@($pair.Split('+'))
        $e.Pot=New-ExpOverlay 122 108
        $potArt=New-ExpImage 'pot' 122 108
        $potArt.ToolTip='鍊金小鍋 · 右鍵收起'
        $e.Pot.Content=$potArt
        $e.Pot.add_MouseRightButtonUp({if($script:exp.Stage -ne 'roll'){Stop-BaobaoExperiment}})
        $e.Bubble=New-ExpOverlay 254 62
        $bubble=[Windows.Controls.Border]::new()
        $bubble.Background='#FFFFF2DB';$bubble.BorderBrush='#FF927260'
        $bubble.BorderThickness='2';$bubble.CornerRadius='15';$bubble.Padding='8,5'
        $bubble.VerticalAlignment='Center'
        $bubble.ToolTip='貝貝豹 · 右鍵結束實驗'
        $e.BubbleText=[Windows.Controls.TextBlock]::new()
        $e.BubbleText.Foreground='#FF5F483B';$e.BubbleText.FontFamily='Microsoft JhengHei UI'
        $e.BubbleText.FontSize=15;$e.BubbleText.TextAlignment='Center';$e.BubbleText.TextWrapping='Wrap'
        $bubble.Child=$e.BubbleText;$e.Bubble.Content=$bubble
        $e.Bubble.add_MouseRightButtonUp({if($script:exp.Stage -ne 'roll'){Stop-BaobaoExperiment}})
        foreach($id in $script:expIds){
            $slot=New-ExpOverlay 48 51
            $card=[Windows.Controls.Border]::new()
            $card.Background='#F9FFF4E1';$card.CornerRadius='13';$card.BorderThickness='2'
            $card.BorderBrush=if($id -in $e.Wanted){'#FFDCA555'}else{'#FFD8C2A7'}
            $card.Tag=$id;$card.Child=(New-ExpImage $id 41 43)
            $card.ToolTip=$script:expLabels[$id];$card.Cursor=[Windows.Input.Cursors]::Hand
            $card.add_MouseLeftButtonUp({param($sender,$ev);$ev.Handled=$true;Give-ExpIngredient ([string]$sender.Tag)})
            $slot.Content=$card;$e.Slots[$id]=$slot
        }
        Set-ExpBubble "我想要 $($script:expLabels[$e.Wanted[0]]) 和 $($script:expLabels[$e.Wanted[1]])。"
        Get-ExpLayout $e
        $e.LastLeft=$window.Left;$e.LastTop=$window.Top
        Open-ExpOverlay $e.Pot;Open-ExpOverlay $e.Bubble
        foreach($slot in $e.Slots.Values){Open-ExpOverlay $slot}
    } catch{
        Stop-BaobaoExperiment
        [void][Windows.MessageBox]::Show(('鍋子打不開：'+$_.Exception.Message),'貝貝豹')
    }
}

function Give-ExpIngredient([string]$id) {
    $e=$script:exp
    if(-not $e -or $e.Stage -ne 'ready' -or $id -notin $script:expIds -or $id -in $e.Given){return}
    $e.Given+= $id
    $e.Stage='toss'
    $slot=$e.Slots[$id]
    $e.From=[Windows.Point]::new(($slot.Left+$slot.Width/2),($slot.Top+$slot.Height/2))
    Close-ExpOverlay $slot
    $e.Hand=Get-ExpScreenPoint $e.Paw ([Windows.Point]::new(15,6))
    $e.Into=[Windows.Point]::new($e.PotPoint.X,($e.PotPoint.Y-19))
    $e.PawOld=$e.Paw.RenderTransform
    $e.PawMove=[Windows.Media.TranslateTransform]::new()
    $e.Paw.RenderTransform=$e.PawMove
    $e.Fly=New-ExpOverlay 43 43
    $e.Fly.Content=New-ExpImage $id 43 43
    $e.Fly.IsHitTestVisible=$false
    Move-ExpOverlay $e.Fly $e.From.X $e.From.Y
    Open-ExpOverlay $e.Fly
    $e.Start=$watch.ElapsedMilliseconds
    Set-ExpBubble '接到了。看我的……！'
}

function Start-ExpFlash($e,[bool]$success) {
    $e.Effect=New-ExpOverlay 104 87
    $burst=[Windows.Controls.TextBlock]::new()
    $burst.Text=if($success){'✦ ✧ ✦'}else{'✹  💨'}
    $burst.FontSize=25;$burst.FontWeight='Bold'
    $burst.Foreground=if($success){'#FFF1B64F'}else{'#FFA48169'}
    $burst.HorizontalAlignment='Center';$burst.VerticalAlignment='Center'
    $e.Effect.Content=$burst;$e.Effect.IsHitTestVisible=$false
    Move-ExpOverlay $e.Effect $e.PotPoint.X ($e.PotPoint.Y-26)
    Open-ExpOverlay $e.Effect
}
function Start-ExpRoll($e) {
    $e.Roll=New-ExpOverlay 322 310
    $grid=[Windows.Controls.Grid]::new();$e.Roll.Content=$grid
    $e.Roll.IsHitTestVisible=$false
    $clone=[Windows.Controls.Image]::new()
    $clone.Width=253.5;$clone.Height=169
    $clone.Source=$artElement.Source;$clone.Clip=$artElement.Clip
    $clone.HorizontalAlignment='Center';$clone.VerticalAlignment='Center'
    $clone.RenderTransformOrigin=[Windows.Point]::new(.5,.5)
    $e.Spin=[Windows.Media.RotateTransform]::new();$clone.RenderTransform=$e.Spin
    [void]$grid.Children.Add($clone)
    Move-ExpOverlay $e.Roll $e.Anchor.X $e.Anchor.Y
    Open-ExpOverlay $e.Roll
    $e.HiddenParts=@($artElement,$eyeLayer,$left,$right,$sleepLabel)
    $e.OldVisibility=@($e.HiddenParts|ForEach-Object{$_.Visibility})
    foreach($part in $e.HiddenParts){$part.Visibility='Hidden'}
    $window.IsHitTestVisible=$false
    $e.Start=$watch.ElapsedMilliseconds
    $e.Stage='roll'
    Set-ExpBubble '砰！'
}
function Start-ExpProduct($e,$product) {
    $e.ProductId=$product[0]
    $e.Product=New-ExpOverlay 78 78
    $img=New-ExpImage $e.ProductId 78 78
    $img.ToolTip=if($e.ProductId -eq 'walkcake'){'點一下，牠就要逃跑了！'}else{$product[1]+' · 點一下收起'}
    if($e.ProductId -eq 'bottle'){$img.ToolTip='左鍵打開瓶裝陽華。'}
    $img.Cursor=[Windows.Input.Cursors]::Hand
    $e.Product.Content=$img
    if($e.ProductId -in @('pudding','jam')){
        $img.ToolTip=if($e.ProductId -eq 'jam'){'把陽華果醬拖到貝貝豹嘴邊。'}else{'拖星星布丁到貝貝豹嘴邊，不知道吃了會怎樣。'}
        $e.Product.add_MouseLeftButtonDown({
            param($sender,$ev)
            if(-not $script:exp -or $script:exp.Stage -ne 'done' -or $ev.ButtonState -ne 'Pressed'){return}
            $ev.Handled=$true
            try{$sender.DragMove()}catch [InvalidOperationException]{return}
            if(-not $sender.IsVisible){return}
            $center=$sender.PointToScreen([Windows.Point]::new($sender.ActualWidth*.5,$sender.ActualHeight*.49))
            $cursor=[Windows.Forms.Cursor]::Position
            $screen=[Windows.Point]::new($cursor.X,$cursor.Y)
            if($script:exp.ProductId -eq 'jam'){
                Invoke-JamDrop ($eyeLayer.PointFromScreen($center)) ($eyeLayer.PointFromScreen($screen))
            }else{
                Invoke-PuddingDrop ($eyeLayer.PointFromScreen($center)) ($eyeLayer.PointFromScreen($screen))
            }
        })
    }
    $e.Product.add_MouseLeftButtonUp({
        if(-not $script:exp -or $script:exp.Stage -ne 'done'){return}
        $recipe=$script:exp.ProductId
        if($recipe -in @('pudding','jam')){return}
        Stop-BaobaoExperiment
        if($recipe -eq 'walkcake'){Show-BaobaoCake -Walking -RecipeSprite (Get-ExpSprite 'walkcake')}
        elseif($recipe -eq 'bottle'){Start-BaobaoEdgeChase}
    })
    $e.Product.add_MouseRightButtonUp({Stop-BaobaoExperiment})
    $center=Limit-Exp ($e.PotPoint.X+$e.Side*66) ($e.Area.Left+42) ($e.Area.Right-42)
    $destY=Limit-Exp ($e.PotPoint.Y-56) ($e.Area.Top+44) ($e.Area.Bottom-42)
    $e.ProductTo=[Windows.Point]::new($center,$destY)
    $e.ProductFrom=[Windows.Point]::new($e.PotPoint.X,($e.PotPoint.Y-21))
    Move-ExpOverlay $e.Product $e.ProductFrom.X $e.ProductFrom.Y
    Open-ExpOverlay $e.Product
    $e.Stage='product'
    $e.Start=$watch.ElapsedMilliseconds
    if($e.ProductId -eq 'pudding'){Set-ExpBubble '星星布丁！那個……可以給我吃嗎？'}
    elseif($e.ProductId -eq 'jam'){Set-ExpBubble '陽華果醬！我保證只舔一口。'}
    elseif($e.ProductId -eq 'bottle'){Set-ExpBubble '瓶裝陽華。裡面的光怎麼自己在動？'}
    else{Set-ExpBubble "成功了！是$($product[1])。"}
}
function Update-BaobaoExperiment([double]$now) {
    $e=$script:exp
    if(-not $e){return}
    try{
        if($e.Stage -eq 'ready'){
            if($e.LastLeft -ne $window.Left -or $e.LastTop -ne $window.Top){
                Get-ExpLayout $e
                $e.LastLeft=$window.Left;$e.LastTop=$window.Top
            }
            return
        }
        switch($e.Stage){
            'toss' {
                $ms=$now-$e.Start
                if($ms -lt 220){
                    $p=Get-ExpArc ($ms/220) $e.From $e.Hand 17
                } else {
                    $t=Limit-Exp (($ms-220)/530) 0 1
                    $p=Get-ExpArc $t $e.Hand $e.Into 86
                    $e.PawMove.X=$e.Side*[Math]::Sin([Math]::PI*$t)*13
                    $e.PawMove.Y=-[Math]::Sin([Math]::PI*$t)*21
                }
                Move-ExpOverlay $e.Fly $p.X $p.Y
                if($ms -lt 750){return}
                Close-ExpOverlay $e.Fly;$e.Fly=$null
                $e.Paw.RenderTransform=$e.PawOld;$e.PawMove=$null
                if($e.Given.Count -lt 2){
                    $e.Stage='ready'
                    $want=@($e.Wanted|Where-Object{$_ -notin $e.Given})
                    Set-ExpBubble "再給我 $($script:expLabels[$want[0]])。"
                    return
                }
                foreach($slot in $e.Slots.Values){Close-ExpOverlay $slot}
                $e.Recipe=Get-BaobaoRecipeKey $e.Given
                $e.Stage='brew';$e.Start=$now
                Set-ExpBubble '咕嚕……咕嚕……'
            }
            'brew' {
                $t=$now-$e.Start
                Move-ExpOverlay $e.Pot ($e.PotPoint.X+([Math]::Sin($t/23)*4*$t/770)) $e.PotPoint.Y
                if($t -lt 770){return}
                Move-ExpOverlay $e.Pot $e.PotPoint.X $e.PotPoint.Y
                $success=$script:expOutputs.ContainsKey($e.Recipe)
                Start-ExpFlash $e $success
                if($success){
                    $script:labKnown[$e.Recipe]=$true
                    [void](Save-BaobaoNotebook)
                    Start-ExpProduct $e $script:expOutputs[$e.Recipe]
                }else{Start-ExpRoll $e}
            }
            'product' {
                $t=Limit-Exp (($now-$e.Start)/680) 0 1
                $p=Get-ExpArc $t $e.ProductFrom $e.ProductTo 67
                Move-ExpOverlay $e.Product $p.X $p.Y
                $e.Effect.Opacity=1-$t
                if($t -ge 1){Close-ExpOverlay $e.Effect;$e.Effect=$null;$e.Stage='done'}
            }
            'roll' {
                $t=Limit-Exp (($now-$e.Start)/2600) 0 1
                $pose=Get-ExpRoll $t $e.Anchor $e.Area
                Move-ExpOverlay $e.Roll $pose[0].X $pose[0].Y
                $e.Spin.Angle=$pose[1]
                if($e.Effect){$e.Effect.Opacity=[Math]::Max(0,1-4*$t)}
                if($t -lt 1){return}
                for($i=0;$i -lt $e.HiddenParts.Count;$i++){$e.HiddenParts[$i].Visibility=$e.OldVisibility[$i]}
                $e.OldVisibility=$null
                $window.IsHitTestVisible=$true
                Close-ExpOverlay $e.Roll;$e.Roll=$null
                Close-ExpOverlay $e.Effect;$e.Effect=$null
                $e.Stage='fizzle';$e.Start=$now
                Set-ExpBubble '……剛才那段不准記進筆記。'
            }
            'fizzle' {if($now-$e.Start -gt 2600){Stop-BaobaoExperiment}}
        }
    }catch{
        Write-Warning ('Experiment animation: '+$_.Exception.Message)
        Stop-BaobaoExperiment
    }
}
