# Head strokes and voice interruptions do not add any keyboard or microphone access.
$script:rub=@{Point=$null;Travel=0.0;Dir=0;At=-10000.0;Until=0.0;Lean=0.0;Aim=0.0}
$script:interview=@{Paused=$false;Count=0;Last=-10000.0;Until=0.0;Sign=$null;Text=$null;FlipAt=0.0;HideAt=0.0}
function Test-BaobaoHead([Windows.Point]$p) {
    return ($p.X -ge 39 -and $p.X -le 177 -and $p.Y -ge 27 -and $p.Y -le 80)
}
function Update-BaobaoHeadStroke([Windows.Point]$p,[double]$now,[bool]$allow) {
    $r=$script:rub
    if(-not $allow -or -not (Test-BaobaoHead $p)){
        $r.Point=$null;$r.Dir=0;$r.Travel=0.0;$r.Until=0.0;$r.Aim=0.0
        return $false
    }
    if($null -eq $r.Point -or $now-$r.At -gt 730){
        $r.Point=$p;$r.At=$now;$r.Travel=0.0;$r.Dir=0
        return ($now -lt $r.Until)
    }
    $dx=$p.X-$r.Point.X;$dy=$p.Y-$r.Point.Y
    if([Math]::Abs($dy) -gt 12 -or [Math]::Abs($dx) -gt 37){
        $r.Point=$p;$r.At=$now;$r.Travel=0.0;$r.Dir=0
        return ($now -lt $r.Until)
    }
    if([Math]::Abs($dx) -ge 1.2){
        $dir=[Math]::Sign($dx)
        if($r.Dir -and $dir -ne $r.Dir -and $r.Travel -ge 10.0){
            $r.Until=$now+620
        }
        if($dir -ne $r.Dir){$r.Travel=0}
        $r.Travel+=[Math]::Abs($dx)
        if($now -lt $r.Until){$r.Until=$now+620}
        $r.Dir=$dir;$r.Point=$p;$r.At=$now
    }
    $active=$now -lt $r.Until
    $r.Aim=if($active){Limit-Exp (($p.X-108)*.09) -4.2 4.2}else{0.0}
    return $active
}
function Remove-BaobaoInterviewSign {
    $i=$script:interview
    if($i.Sign){Close-ExpOverlay $i.Sign}
    $i.Sign=$null;$i.Text=$null;$i.FlipAt=0.0;$i.HideAt=0.0
}
function Move-BaobaoInterviewSign {
    $i=$script:interview
    if(-not $i.Sign){return}
    $area=Get-ExpArea
    $head=Get-ExpScreenPoint $artElement ([Windows.Point]::new(112,29))
    $cx=Limit-Exp $head.X ($area.Left+103) ($area.Right-103)
    $y=if($head.Y-40 -gt $area.Top+30){$head.Y-40}else{$head.Y+141}
    $y=Limit-Exp $y ($area.Top+31) ($area.Bottom-31)
    Move-ExpOverlay $i.Sign $cx $y
}
function Show-BaobaoInterviewSign([string]$text,[double]$now,[double]$seconds) {
    $i=$script:interview
    if(-not $i.Sign){
        $i.Sign=New-ExpOverlay 204 62
        $i.Sign.IsHitTestVisible=$false
        $paper=[Windows.Controls.Border]::new()
        $paper.Background='#FFFFEED0';$paper.BorderBrush='#FF937365';$paper.BorderThickness='2'
        $paper.CornerRadius='8';$paper.VerticalAlignment='Center';$paper.Padding='7,5'
        $i.Text=[Windows.Controls.TextBlock]::new()
        $i.Text.Foreground='#FF62483B';$i.Text.FontFamily='Microsoft JhengHei UI'
        $i.Text.FontSize=13;$i.Text.FontWeight='SemiBold';$i.Text.TextWrapping='Wrap';$i.Text.TextAlignment='Center'
        $paper.Child=$i.Text;$i.Sign.Content=$paper
        $i.Text.Text=$text
        Move-BaobaoInterviewSign
        Open-ExpOverlay $i.Sign
    }else{$i.Text.Text=$text}
    $i.HideAt=if($seconds -gt 0){$now+$seconds*1000}else{0}
}
function On-BaobaoVoiceTap([double]$now) {
    $i=$script:interview
    if(-not $script:voiceEnabled -or $i.Paused -or $now-$i.Last -lt 85){return}
    $i.Last=$now
    if($now -lt $i.Until){
        if($script:voicePlayer){$script:voicePlayer.Stop()}
        $i.Count++
        if($i.Count -ge 3){
            $i.Paused=$true;$i.Until=0
            Show-BaobaoInterviewSign "實驗結果：妳連三秒都等不了。" $now 0
            $i.FlipAt=$now+2250
            return
        }
        Show-BaobaoInterviewSign ('紀錄打斷次數：' + ('丨' * $i.Count)) $now 1.35
    }else{$i.Count=0}
    Play-BaobaoVoice
}
function Complete-BaobaoCakeBite {
    $i=$script:interview
    if(-not $i.Paused){return}
    $i.Paused=$false;$i.Count=0;$i.FlipAt=0;$i.Until=0
    $now=$watch.ElapsedMilliseconds
    Show-BaobaoInterviewSign '……好吧。' $now 1.45
    if($script:voiceEnabled){Play-BaobaoVoice}
}
function Update-BaobaoInterview([double]$now) {
    $i=$script:interview
    if($i.FlipAt -gt 0 -and $now -ge $i.FlipAt){
        $i.FlipAt=0
        Show-BaobaoInterviewSign '✦  暫停受訪' $now 0
    }
    if($i.HideAt -gt 0 -and $now -ge $i.HideAt){Remove-BaobaoInterviewSign}
}
