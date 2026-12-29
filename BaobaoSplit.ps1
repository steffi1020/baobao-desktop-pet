# Star pudding is the only snack that triggers the impostor game.
$script:split = $null
function Test-PuddingAtMouth([Windows.Point]$snackCenter,[Windows.Point]$pointer) {
    return ((Test-BaobaoMouth $snackCenter) -or (Test-BaobaoMouth $pointer))
}
function Invoke-PuddingDrop([Windows.Point]$snackCenter,[Windows.Point]$pointer) {
    if(-not $script:exp -or $script:exp.Stage -ne 'done' -or $script:exp.ProductId -ne 'pudding'){return}
    if(-not (Test-PuddingAtMouth $snackCenter $pointer)){return}
    Stop-BaobaoExperiment
    Start-BaobaoSplit
}
function Get-SplitTargets([Windows.Rect]$area,[double]$width,[double]$height) {
    $hw=$width*.5;$hh=$height*.5
    $minX=$area.Left+$hw+3;$maxX=$area.Right-$hw-3
    $minY=$area.Top+$hh+3;$maxY=$area.Bottom-$hh-3
    $coords=@(@(.18,.68),@(.50,.34),@(.82,.66))
    if($area.Width -lt 3*$width){$coords=@(@(.17,.22),@(.82,.49),@(.20,.80))}
    foreach($c in $coords){
        [Windows.Point]::new(($minX+($maxX-$minX)*$c[0]),($minY+($maxY-$minY)*$c[1]))
    }
}
function New-SplitActor([int]$index) {
    $overlay=New-ExpOverlay $window.Width $window.Height
    $reader=[Xml.XmlNodeReader]::new($markup)
    try{$template=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    $body=$template.FindName('Art')
    $body.Source=$artElement.Source
    $body.Clip=$artElement.Clip
    $leftClone=$template.FindName('LeftPaw')
    $rightClone=$template.FindName('RightPaw')
    $cloneKeys=$template.FindName('Keys')
    foreach($key in $keys.Children){
        $k=[Windows.Controls.Border]::new()
        $k.CornerRadius=$key.CornerRadius
        $k.Margin=$key.Margin
        $k.Background=$keyOff
        [void]$cloneKeys.Children.Add($k)
    }
    $visual=$template.Content
    $template.Content=$null
    $overlay.Content=$visual
    $overlay.Tag=$index
    $overlay.Cursor=[Windows.Input.Cursors]::Hand
    $overlay.add_MouseLeftButtonUp({param($sender,$e);$e.Handled=$true;Select-BaobaoSplit ([int]$sender.Tag)})
    $overlay.add_MouseRightButtonUp({Stop-BaobaoSplit})
    return @{Win=$overlay; Left=$leftClone; Right=$rightClone; Keys=$cloneKeys; Gone=$false; PopAt=$null; Pose=-1}
}
function Set-SplitPose($actor,[int]$pose) {
    if($actor.Pose -eq $pose){return}
    $actor.Pose=$pose
    [Windows.Controls.Canvas]::SetTop($actor.Left, $(if($pose -eq 1){141}else{128}))
    [Windows.Controls.Canvas]::SetTop($actor.Right, $(if($pose -eq 2){141}else{128}))
    $actor.Keys.Children[10].Background=if($pose -eq 1){$keyOn}else{$keyOff}
    $actor.Keys.Children[16].Background=if($pose -eq 2){$keyOn}else{$keyOff}
}
function Start-BaobaoSplit {
    Stop-BaobaoSplit
    $d=@{Actors=@();Phase='scatter';Anchor=[Windows.Point]::new(($window.Left+$window.Width/2),($window.Top+$window.Height/2));True=(Get-Random -Minimum 0 -Maximum 3);Born=$watch.ElapsedMilliseconds;Hidden=$false}
    $script:split=$d
    try{
        $area=Get-ExpArea
        $dest=@(Get-SplitTargets $area $window.Width $window.Height)
        for($i=0;$i -lt 3;$i++){
            $actor=New-SplitActor $i
            $actor.To=$dest[$i]
            $d.Actors+=$actor
            Set-SplitPose $actor 0
            Move-ExpOverlay $actor.Win $d.Anchor.X $d.Anchor.Y
            Open-ExpOverlay $actor.Win
        }
        $windowOpacity=$window.Opacity
        $d.OriginalOpacity=$windowOpacity
        $d.OriginalHit=$window.IsHitTestVisible
        $d.Hidden=$true
        $window.Opacity=0
        $window.IsHitTestVisible=$false
    }catch{
        Write-Warning ('Pudding split: '+$_.Exception.Message)
        Stop-BaobaoSplit
    }
}
function Stop-BaobaoSplit {
    if(-not $script:split){return}
    $d=$script:split
    $script:split=$null
    foreach($actor in $d.Actors){Close-ExpOverlay $actor.Win}
    if($d.Hidden){$window.Opacity=$d.OriginalOpacity;$window.IsHitTestVisible=$d.OriginalHit}
}
function Select-BaobaoSplit([int]$index) {
    $d=$script:split
    if(-not $d -or $d.Phase -ne 'find' -or $index -lt 0 -or $index -ge $d.Actors.Count){return}
    $actor=$d.Actors[$index]
    if($actor.Gone -or $null -ne $actor.PopAt){return}
    if($index -eq $d.True){
        Stop-BaobaoSplit
        $script:snackUntil=$watch.ElapsedMilliseconds+1050
        $snackHeart.Opacity=1
    }else{
        $actor.PopAt=$watch.ElapsedMilliseconds
        $actor.Win.IsHitTestVisible=$false
        $scale=[Windows.Media.ScaleTransform]::new(1,1)
        $actor.Win.Content.RenderTransformOrigin=[Windows.Point]::new(.5,.5)
        $actor.Win.Content.RenderTransform=$scale
        $actor.PopScale=$scale
    }
}
function Update-BaobaoSplit([double]$now,[int]$pose){
    $d=$script:split
    if(-not $d){return}
    try{
        $ms=$now-$d.Born
        if($ms -gt 45000){Stop-BaobaoSplit;return}
        if($d.Phase -eq 'scatter'){
            $t=Limit-Exp ($ms/720) 0 1
            foreach($actor in $d.Actors){
                $p=Get-ExpArc $t $d.Anchor $actor.To 48
                Move-ExpOverlay $actor.Win $p.X $p.Y
            }
            if($t -ge 1){$d.Phase='find'}
        }
        if($d.Phase -eq 'find'){
            for($i=0;$i -lt $d.Actors.Count;$i++){
                $actor=$d.Actors[$i]
                if($actor.Gone){continue}
                if($null -ne $actor.PopAt){
                    $t=Limit-Exp (($now-$actor.PopAt)/240) 0 1
                    $actor.PopScale.ScaleX=1-$t*.8
                    $actor.PopScale.ScaleY=$actor.PopScale.ScaleX
                    $actor.Win.Opacity=1-$t
                    if($t -ge 1){Close-ExpOverlay $actor.Win;$actor.Gone=$true}
                    continue
                }
                $newPose=if($i -eq $d.True -and $pose -in @(1,2)){$pose}else{0}
                Set-SplitPose $actor $newPose
            }
        }
    }catch{
        Write-Warning ('Find Baobao: '+$_.Exception.Message)
        Stop-BaobaoSplit
    }
}
