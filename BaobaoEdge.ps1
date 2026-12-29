# Bottled Sunshine follows the current display's working edge, not the taskbar or other screens.
$script:edgeChase=$null
function Get-EdgeTrack([Windows.Rect]$area,[Windows.Point]$origin){
    $gap=3.0
    $rect=[Windows.Rect]::new(($area.Left+$gap),($area.Top+$gap),([Math]::Max(1,$area.Width-2*$gap)),([Math]::Max(1,$area.Height-2*$gap)))
    $r=[Math]::Min(110.0,[Math]::Min($rect.Width,$rect.Height)*.23)
    $h=$rect.Width-2*$r
    $v=$rect.Height-2*$r
    $arc=$r*[Math]::PI*.5
    $dist=@([Math]::Abs($origin.Y-$rect.Top),[Math]::Abs($origin.X-$rect.Right),[Math]::Abs($origin.Y-$rect.Bottom),[Math]::Abs($origin.X-$rect.Left))
    $side=0
    for($i=1;$i -lt 4;$i++){if($dist[$i] -lt $dist[$side]){$side=$i}}
    $x=Limit-Exp ($origin.X-$rect.Left-$r) 0 $h
    $y=Limit-Exp ($origin.Y-$rect.Top-$r) 0 $v
    $off=switch($side){
        0 {$x}
        1 {$h+$arc+$y}
        2 {$h+$v+2*$arc+($h-$x)}
        3 {2*$h+$v+3*$arc+($v-$y)}
    }
    return @{Rect=$rect;Radius=$r;H=$h;V=$v;Arc=$arc;Offset=[double]$off;Loop=2*($h+$v)+4*$arc}
}
function Get-EdgeContact($track,[double]$distance){
    $r=$track.Radius
    $q=$track.Rect
    $p=($distance+$track.Offset)%$track.Loop
    if($p -lt 0){$p+=$track.Loop}
    $lengths=@($track.H,$track.Arc,$track.V,$track.Arc,$track.H,$track.Arc,$track.V,$track.Arc)
    $index=0
    while($index -lt 7 -and $p -gt $lengths[$index]){$p-=$lengths[$index];$index++}
    switch($index){
        0 {return @{Foot=[Windows.Point]::new(($q.Left+$r+$p),$q.Top);Angle=180.0}}
        2 {return @{Foot=[Windows.Point]::new($q.Right,($q.Top+$r+$p));Angle=270.0}}
        4 {return @{Foot=[Windows.Point]::new(($q.Right-$r-$p),$q.Bottom);Angle=360.0}}
        6 {return @{Foot=[Windows.Point]::new($q.Left,($q.Bottom-$r-$p));Angle=450.0}}
    }
    $turn=($index-1)/2
    $centers=@(
        [Windows.Point]::new(($q.Right-$r),($q.Top+$r)),
        [Windows.Point]::new(($q.Right-$r),($q.Bottom-$r)),
        [Windows.Point]::new(($q.Left+$r),($q.Bottom-$r)),
        [Windows.Point]::new(($q.Left+$r),($q.Top+$r))
    )
    $c=$centers[$turn]
    $phi=(-[Math]::PI*.5)+$turn*[Math]::PI*.5+$p/$r
    return @{Foot=[Windows.Point]::new(($c.X+$r*[Math]::Cos($phi)),($c.Y+$r*[Math]::Sin($phi)));Angle=(270+$phi*180/[Math]::PI)}
}
function Get-EdgeInsetPoint($contact,[double]$inset){
    $rad=$contact.Angle*[Math]::PI/180.0
    return [Windows.Point]::new(($contact.Foot.X+$inset*[Math]::Sin($rad)),($contact.Foot.Y-$inset*[Math]::Cos($rad)))
}
function Get-EdgeChaseFrame($track,[Windows.Point]$origin,[double]$ms,[double]$belly=50.0){
    $duration=600000.0
    $entry=1450.0
    $returnAt=$duration-1450.0
    if($ms -ge $duration){return @{Pet=$origin;Flower=$origin;ScaleX=1.0;ScaleY=1.0;Angle=0.0;Done=$true}}
    $laps=[Math]::Max(1,[Math]::Round(58.0*(($returnAt-$entry)/1000.0)/$track.Loop))
    $progress=Limit-Exp (($ms-$entry)/($returnAt-$entry)) 0 1
    $distance=$track.Loop*$laps*$progress
    $phase=$ms*.008
    $b=[Math]::Sin($phase)
    $amplitude=1.0
    $join=Get-EdgeContact $track 0
    $joinAngle=(($join.Angle+180.0)%360.0)-180.0
    $ease=Limit-Exp ([Math]::Min($ms-$entry,$returnAt-$ms)/780.0) 0 1
    $contact=Get-EdgeContact $track ($distance+2.7*$ease*$b)
    $angle=$contact.Angle
    if($ms -lt $entry){
        $t=Limit-Exp ($ms/$entry) 0 1
        $smooth=$t*$t*(3-2*$t)
        $amplitude=$t
        $dest=Get-EdgeInsetPoint $join ($belly*(1.0-$b*.08*$amplitude))
        $pet=Get-ExpArc $smooth $origin $dest 4
        $angle=$joinAngle*$smooth
    }elseif($ms -gt $returnAt){
        $t=Limit-Exp (($ms-$returnAt)/($duration-$returnAt)) 0 1
        $smooth=$t*$t*(3-2*$t)
        $amplitude=1-$t
        $dest=Get-EdgeInsetPoint $join ($belly*(1.0-$b*.08*$amplitude))
        $pet=Get-ExpArc $smooth $dest $origin 3
        $angle=$joinAngle*(1-$smooth)
    }else{
        $pet=Get-EdgeInsetPoint $contact ($belly*(1.0-$b*.08))
    }
    $light=Get-EdgeContact $track ($distance+105)
    $flower=Get-EdgeInsetPoint $light (20+5*[Math]::Cos($phase*.62))
    return @{Pet=$pet;Flower=$flower;ScaleX=(1.0+$b*.105*$amplitude);ScaleY=(1.0-$b*.08*$amplitude);Angle=$angle;Done=$false;Contact=$contact}
}

function Stop-BaobaoEdgeChase {
    $r=$script:edgeChase
    if(-not $r){return}
    $script:edgeChase=$null
    Close-ExpOverlay $r.Win
    Close-ExpOverlay $r.Flower
    if($r.Saved){
        foreach($part in $r.Saved){$part.Element.Visibility=$part.State}
    }
    if($r.Sign -and $script:interview.Sign -eq $r.Sign){$r.Sign.Opacity=1}
}
function Start-BaobaoEdgeChase {
    if($script:edgeChase -or $script:split){return}
    $r=@{}
    $script:edgeChase=$r
    try{
        $r.Home=Get-ExpScreenPoint $artElement ([Windows.Point]::new(126.75,84.5))
        $r.Track=Get-EdgeTrack (Get-ExpArea) $r.Home
        $r.Win=New-ExpOverlay 292 292
        $body=[Windows.Controls.Image]::new()
        $body.Width=226;$body.Height=150.667
        $body.Source=$artElement.Source
        $g=$artElement.Clip.Clone()
        $g.Transform=[Windows.Media.ScaleTransform]::new((226.0/253.5),(226.0/253.5))
        $body.Clip=$g
        $body.RenderTransformOrigin=[Windows.Point]::new(.5,.5)
        $r.Belly=[Math]::Max(20.0,$g.Bounds.Bottom-$body.Height*.5)
        $r.Squash=[Windows.Media.ScaleTransform]::new()
        $r.Tilt=[Windows.Media.RotateTransform]::new()
        $transforms=[Windows.Media.TransformGroup]::new()
        [void]$transforms.Children.Add($r.Squash)
        [void]$transforms.Children.Add($r.Tilt)
        $body.RenderTransform=$transforms
        $body.Cursor=[Windows.Input.Cursors]::Hand
        $body.ToolTip='點一下，讓貝貝豹回鍵盤前。'
        $r.Win.Content=$body
        $r.Win.add_MouseLeftButtonUp({param($sender,$ev);$ev.Handled=$true;Stop-BaobaoEdgeChase})
        $r.Flower=New-ExpOverlay 34 34
        $r.Flower.Content=New-ExpImage 'petal' 31 31
        $r.Flower.IsHitTestVisible=$false
        $p=Get-EdgeInsetPoint (Get-EdgeContact $r.Track 105) 20
        Move-ExpOverlay $r.Flower $p.X $p.Y
        Move-ExpOverlay $r.Win $r.Home.X $r.Home.Y
        Open-ExpOverlay $r.Flower
        Open-ExpOverlay $r.Win
        $r.Saved=@(foreach($part in @($artElement,$eyeLayer,$left,$right,$sleepLabel)){
            @{Element=$part;State=$part.Visibility}
        })
        foreach($part in $r.Saved){$part.Element.Visibility='Hidden'}
        if($script:interview.Sign){$r.Sign=$script:interview.Sign;$r.Sign.Opacity=0}
        $r.Born=$watch.ElapsedMilliseconds
    }catch{
        Write-Warning ('Sunshine crawl: '+$_.Exception.Message)
        Stop-BaobaoEdgeChase
    }
}
function Update-BaobaoEdgeChase([double]$now){
    $r=$script:edgeChase
    if(-not $r){return}
    $frame=Get-EdgeChaseFrame $r.Track $r.Home ($now-$r.Born) $r.Belly
    if($frame.Done){Stop-BaobaoEdgeChase;return}
    Move-ExpOverlay $r.Win $frame.Pet.X $frame.Pet.Y
    Move-ExpOverlay $r.Flower $frame.Flower.X $frame.Flower.Y
    $r.Squash.ScaleX=$frame.ScaleX
    $r.Squash.ScaleY=$frame.ScaleY
    $r.Tilt.Angle=$frame.Angle
}
