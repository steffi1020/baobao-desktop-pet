param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This desktop pet runs on Windows.' }
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') { throw 'Start the pet using Start-Baobao.bat.' }
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
$source = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Interop;

public sealed class BaobaoInput : IDisposable {
    [StructLayout(LayoutKind.Sequential)]
    private struct Device { public ushort page, usage; public uint flags; public IntPtr target; }
    [DllImport("user32.dll", SetLastError=true)]
    private static extern bool RegisterRawInputDevices(Device[] devices, uint count, uint size);
    [DllImport("user32.dll")]
    private static extern uint GetRawInputData(IntPtr input, uint command, IntPtr buffer, ref uint size, uint headerSize);
    private HwndSource source;
    private IntPtr buffer = IntPtr.Zero;
    private readonly HwndSourceHook hook;
    private static readonly uint Header = (uint)(8 + 2 * IntPtr.Size);
    public event Action Tapped;
    public BaobaoInput() { hook = Handle; }
    public void Start(HwndSource host) {
        if (host == null || host.Handle == IntPtr.Zero) throw new ArgumentException("No desktop window");
        if (source != null) throw new InvalidOperationException("Already listening");
        buffer = Marshal.AllocHGlobal(64);
        if (!SetDevice(0x100, host.Handle)) {
            Marshal.FreeHGlobal(buffer); buffer = IntPtr.Zero;
            throw new InvalidOperationException("Raw Input error " + Marshal.GetLastWin32Error());
        }
        source = host;
        source.AddHook(hook);
    }
    private static bool SetDevice(uint flags, IntPtr handle) {
        return RegisterRawInputDevices(new [] { new Device { page = 1, usage = 6, flags = flags, target = handle } },
            1, (uint)Marshal.SizeOf(typeof(Device)));
    }
    private IntPtr Handle(IntPtr window, int msg, IntPtr wParam, IntPtr lParam, ref bool handled) {
        if (msg == 0xFF && buffer != IntPtr.Zero) {
            uint size = 64;
            uint got = GetRawInputData(lParam, 0x10000003, buffer, ref size, Header);
            if (got != uint.MaxValue && got >= Header + 4 && Marshal.ReadInt32(buffer) == 1) {
                // Inspect the make/break flag only. Do not read or translate key identity.
                AcceptFlags(Marshal.ReadInt16(buffer, (int)Header + 2));
            }
        }
        return IntPtr.Zero;
    }
    public void AcceptFlags(short flags) {
        if ((flags & 1) != 0) return;
        var callback = Tapped;
        if (callback != null) callback();
    }
    public void Dispose() {
        if (source != null) { source.RemoveHook(hook); SetDevice(1, IntPtr.Zero); source = null; }
        if (buffer != IntPtr.Zero) { Marshal.FreeHGlobal(buffer); buffer = IntPtr.Zero; }
    }
}
public static class BaobaoIdle {
    [StructLayout(LayoutKind.Sequential)]
    private struct LastInput { public uint size, tick; }
    [DllImport("user32.dll")]
    private static extern bool GetLastInputInfo(ref LastInput info);
    public static uint Milliseconds() {
        var info = new LastInput { size = (uint)Marshal.SizeOf(typeof(LastInput)) };
        return GetLastInputInfo(ref info) ? unchecked((uint)Environment.TickCount - info.tick) : 0;
    }
    public static bool ShouldSleep(uint milliseconds) { return milliseconds >= 900000; }
}
public sealed class BaobaoMotion {
    private int side;
    private long last = -10000;
    public void Tap(long ms) {
        if (ms - last < 28) return;
        side = side == 1 ? 2 : 1;
        last = ms;
    }
    // 0 = rest, 1 = left paw, 2 = right paw, 3 = alert between presses.
    public int At(long ms) {
        long age = ms - last;
        if (age < 116) return side;
        return age < 1700 ? 3 : 0;
    }
}
'@
Add-Type -TypeDefinition $source -ReferencedAssemblies ([Windows.Interop.HwndSource].Assembly.Location),([Windows.Window].Assembly.Location),([Windows.Threading.Dispatcher].Assembly.Location)
$artPath = Join-Path $PSScriptRoot 'baobao.jpg'
if (-not (Test-Path -LiteralPath $artPath)) { throw 'Keep baobao.jpg in the same folder as the launcher.' }
$art = New-Object Windows.Media.Imaging.BitmapImage
$art.BeginInit()
$art.CacheOption = 'OnLoad'
$art.UriSource = [Uri]::new($artPath)
$art.EndInit()
$art.Freeze()
$motion = New-Object BaobaoMotion
$listener = New-Object BaobaoInput
$watch = [Diagnostics.Stopwatch]::StartNew()
if ($SelfTest) {
    $script:tapCount = 0
    $listener.add_Tapped([Action]{ $script:tapCount++ })
    $listener.AcceptFlags(1)
    $listener.AcceptFlags(2)
    if ($tapCount -ne 1) { throw 'Bad event filter' }
    $motion.Tap(100)
    if ($motion.At(110) -ne 1) { throw 'Bad left pose' }
    $motion.Tap(108)
    if ($motion.At(110) -ne 1) { throw 'Bad debounce' }
    $motion.Tap(200)
    if ($motion.At(210) -ne 2 -or $motion.At(400) -ne 3 -or $motion.At(1900) -ne 0) { throw 'Bad pose sequence' }
    if (([BaobaoIdle]::ShouldSleep(899999)) -or (-not ([BaobaoIdle]::ShouldSleep(900000))) -or ([BaobaoIdle]::ShouldSleep(0))) { throw 'Bad sleep threshold' }
    if ($art.PixelWidth -lt 300) { throw 'Art failed to load' }
}
[xml]$markup = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="貝貝豹・打字桌寵" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
  Width="282" Height="205" Topmost="True" ShowInTaskbar="False" ResizeMode="NoResize" ShowActivated="False">
  <Border Padding="8">
    <Canvas Width="264" Height="187" ClipToBounds="True">
      <Image x:Name="Art" Canvas.Left="5" Canvas.Top="0" Width="253.5" Height="169" Stretch="Uniform">
        <Image.RenderTransform><TransformGroup><ScaleTransform x:Name="ChestBreath" CenterX="108" CenterY="145"/><TranslateTransform x:Name="Dip"/></TransformGroup></Image.RenderTransform>
      </Image>
      <Canvas x:Name="Eyes" Canvas.Left="5" Canvas.Top="0" Width="253.5" Height="169" IsHitTestVisible="False"><Canvas.RenderTransform><ScaleTransform x:Name="EyeBreath" CenterX="108" CenterY="145"/></Canvas.RenderTransform>
        <Canvas x:Name="EyesAwake">
          <Path Data="M 79,83.4 L 93.5,83.4 Q 96,83.4 96,86 L 96,94 Q 95,101 86,101 Q 77.5,101 77.2,94 L 76.7,87 Q 76.7,84.5 79,83.4 Z" Fill="#FFF0DE"/>
          <Path Data="M 122,83.2 L 137,85.3 Q 139.3,85.8 139.3,88 L 137.3,95 Q 135.8,101 129,101 Q 121.2,101 120.5,94 L 119.8,86 Q 119.8,84 122,83.2 Z" Fill="#FFF1DE"/>
          <Canvas Clip="M 76.5,86.6 L 95,85.9 L 97.2,101.8 L 76.1,101.8 Z">
            <Path x:Name="IrisL" Canvas.Left="79.2" Canvas.Top="84.8" Data="M 0,0 H 14.5 V 6.5 C 14.5,12 11.7,14.3 7.25,14.3 C 2.8,14.3 0,11.6 0,6.5 Z">
              <Path.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#70ADB5" Offset="0"/><GradientStop Color="#89C2C6" Offset="1"/></LinearGradientBrush></Path.Fill>
            </Path>
          </Canvas>
          <Canvas Clip="M 119.5,85.5 L 138.7,87.1 L 140.3,101.8 L 119,101.8 Z">
            <Path x:Name="IrisR" Canvas.Left="121.8" Canvas.Top="85.2" Data="M 0,0 H 14.5 V 6.5 C 14.5,12 11.7,14.3 7.25,14.3 C 2.8,14.3 0,11.6 0,6.5 Z">
              <Path.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#70ADB5" Offset="0"/><GradientStop Color="#89C2C6" Offset="1"/></LinearGradientBrush></Path.Fill>
            </Path>
          </Canvas>
          <Path Data="M 78.6,86.6 Q 86,86.0 93.7,85.9 M 122.0,86.1 Q 129.7,86.6 137.1,87.5" Stroke="#505145" StrokeThickness="3.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
        <Canvas x:Name="EyesAsleep" Visibility="Collapsed">
          <Path Data="M 79,83.4 L 93.5,83.4 Q 96,83.4 96,86 L 96,94 Q 95,101 86,101 Q 77.5,101 77.2,94 L 76.7,87 Q 76.7,84.5 79,83.4 Z" Fill="#FFF0DE"/>
          <Path Data="M 122,83.2 L 137,85.3 Q 139.3,85.8 139.3,88 L 137.3,95 Q 135.8,101 129,101 Q 121.2,101 120.5,94 L 119.8,86 Q 119.8,84 122,83.2 Z" Fill="#FFF1DE"/>
          <Path Data="M 78.9,91.9 Q 85.8,97.0 93,91.7 M 122.6,91.8 Q 129,97.1 136.1,92.1" Stroke="#505145" StrokeThickness="2.3" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Canvas>
      <Border Canvas.Left="63" Canvas.Top="141" Width="129" Height="40" CornerRadius="9" Background="#765F51">
        <Border Margin="1,1,1,4" Background="#DDBE9E" CornerRadius="8">
          <UniformGrid x:Name="Keys" Rows="3" Columns="9" Margin="5,4,5,3"/>
        </Border>
      </Border>
      <Border x:Name="LeftPaw" Canvas.Left="76" Canvas.Top="128" Width="29" Height="20" CornerRadius="13" BorderBrush="#876A57" BorderThickness="1.5" Background="#F6DEC0">
        <Border Margin="7,4,10,3" CornerRadius="4" Background="#DCC1A9"/>
      </Border>
      <Border x:Name="RightPaw" Canvas.Left="145" Canvas.Top="128" Width="29" Height="20" CornerRadius="13" BorderBrush="#876A57" BorderThickness="1.5" Background="#F6DEC0">
        <Border Margin="10,4,7,3" CornerRadius="4" Background="#DCC1A9"/>
      </Border>
      <TextBlock x:Name="SnackHeart" Canvas.Left="134" Canvas.Top="8" Foreground="#DF8D80" FontSize="30" FontWeight="Bold" Text="♥" Opacity="0" IsHitTestVisible="False"/>
      <TextBlock x:Name="Nap" Opacity="0" Canvas.Left="210" Canvas.Top="10" Foreground="#806A57" FontWeight="SemiBold" FontSize="15" Text="z z"/>
    </Canvas>
  </Border>
</Window>
'@
$xmlReader = New-Object System.Xml.XmlNodeReader $markup
$window = [Windows.Markup.XamlReader]::Load($xmlReader)
$xmlReader.Dispose()
$clipPath = Join-Path $PSScriptRoot 'baobao-mask.txt'
$iconPath = Join-Path $PSScriptRoot 'baobao-tray.ico'
$clip = [Windows.Media.Geometry]::Parse([IO.File]::ReadAllText($clipPath))
$clip.Freeze()
$trayIcon = [Drawing.Icon]::new($iconPath)
if ($SelfTest) { $trayIcon.Dispose() }
if ($SelfTest) { 'PASS: XAML, artwork, keyboard make/break filter, alternating poses, idle timeout.'; return }
$artElement = $window.FindName('Art')
$artElement.Source = $art
$artElement.Clip = $clip
$dip = $window.FindName('Dip')
$left = $window.FindName('LeftPaw')
$right = $window.FindName('RightPaw')
$sleepLabel = $window.FindName('Nap')
$eyeLayer = $window.FindName('Eyes')
$chestBreath = $window.FindName('ChestBreath')
$eyeBreath = $window.FindName('EyeBreath')
$script:breathPhase = 0.0
$script:breathTime = $watch.ElapsedMilliseconds
$script:breathDepth = 0.018
$awakeEyes = $window.FindName('EyesAwake')
$sleepEyes = $window.FindName('EyesAsleep')
$irisL = $window.FindName('IrisL')
$irisR = $window.FindName('IrisR')
$script:eyeX = 0.0
$script:eyeY = 0.0
$script:asleep = $false
$keys = $window.FindName('Keys')
$brush = New-Object Windows.Media.BrushConverter
$keyOff = $brush.ConvertFromString('#FFF5E6')
$keyOn = $brush.ConvertFromString('#F6CA69')
for ($i = 0; $i -lt 27; $i++) {
    $key = New-Object Windows.Controls.Border
    $key.Background = $keyOff
    $key.Margin = '1'
    $key.CornerRadius = '2'
    [void]$keys.Children.Add($key)
}
$snackHeart = $window.FindName('SnackHeart')
$script:snackUntil = 0L
$script:cakeWindow = $null
$script:cakeBorn = 0L
$script:cakeFrom = 0.0
$script:cakeTo = 0.0
$script:cakeDropping = $false
$script:cakeBitmap = $null
function Test-BaobaoMouth([Windows.Point]$point) {
    return $point.X -ge 72 -and $point.X -le 157 -and $point.Y -ge 88 -and $point.Y -le 153
}
$script:cakeWalking = $false
function Get-BaobaoCakeHop([double]$Seconds,[double]$Start,[double]$End) {
    $phase = [Math]::Max(0.0,$Seconds) % 4.4
    $fraction = 1.0 - [Math]::Abs($phase / 2.2 - 1.0)
    return [Windows.Point]::new(($Start + ($End-$Start)*$fraction),(-8.0*[Math]::Abs([Math]::Sin($Seconds*8.0))))
}
function Show-BaobaoCake {
    param([switch]$Walking,[Windows.Media.ImageSource]$RecipeSprite)
    if ($null -ne $script:cakeWindow) {
        # An uneaten cake is moved back into reach rather than duplicated.
        $script:cakeWindow.Close()
    }
    try {
        if ($null -eq $script:cakeBitmap) {
            $bitmap = [Windows.Media.Imaging.BitmapImage]::new()
            $bitmap.BeginInit()
            $bitmap.CacheOption = 'OnLoad'
            $bitmap.UriSource = [Uri]::new((Join-Path $PSScriptRoot 'cake.png'))
            $bitmap.EndInit()
            $bitmap.Freeze()
            $script:cakeBitmap = $bitmap
        }
        $cake = [Windows.Window]::new()
        $cake.WindowStyle = 'None'
        $cake.AllowsTransparency = $true
        $cake.Background = [Windows.Media.Brushes]::Transparent
        $cake.ResizeMode = 'NoResize'
        $cake.ShowInTaskbar = $false
        $cake.ShowActivated = $false
        $cake.Topmost = $true
        $cake.Width = 66
        $cake.Height = 60
        $cake.WindowStartupLocation = 'Manual'
        $cake.Owner = $window
        $pic = [Windows.Controls.Image]::new()
        $pic.Source = if ($RecipeSprite) { $RecipeSprite } else { $script:cakeBitmap }
        $pic.Stretch = 'Uniform'
        $pic.Cursor = [Windows.Input.Cursors]::Hand
        $pic.ToolTip = '拖到貝貝豹臉旁再放開'
        $cake.Content = $pic
        $cake.add_Closed({
            $script:cakeWindow = $null
            $script:cakeDropping = $false
            $script:cakeWalking = $false
        })
        $cake.add_MouseLeftButtonDown({
            param($sender,$event)
            if ($event.ChangedButton -ne 'Left' -or $event.ButtonState -ne 'Pressed') { return }
            $event.Handled = $true
            $script:cakeDropping = $false
            $script:cakeWalking = $false
            try { $sender.DragMove() } catch [InvalidOperationException] { return }
            if (-not $sender.IsVisible) { return }
            $center = $sender.PointToScreen([Windows.Point]::new($sender.ActualWidth * 0.5,$sender.ActualHeight * 0.48))
            $nearCat = $eyeLayer.PointFromScreen($center)
            $cursor = [Windows.Forms.Cursor]::Position
            $release = $eyeLayer.PointFromScreen([Windows.Point]::new($cursor.X,$cursor.Y))
            if ((Test-BaobaoMouth $nearCat) -or (Test-BaobaoMouth $release)) {
                $sender.Close()
                $script:snackUntil = $watch.ElapsedMilliseconds + 1050
                $snackHeart.Opacity = 1
                Complete-BaobaoCakeBite
            }
        })
        $cake.add_MouseRightButtonUp({ param($sender,$event) $sender.Close(); $event.Handled=$true })
        $leftEdge = [Windows.SystemParameters]::VirtualScreenLeft + 4
        $rightEdge = $leftEdge + [Windows.SystemParameters]::VirtualScreenWidth - 74
        $x = if ($window.Left - 88 -ge $leftEdge) { $window.Left - 88 } else { $window.Left + $window.Width + 8 }
        $cake.Left = [Math]::Max($leftEdge,[Math]::Min($rightEdge,$x))
        $topEdge = [Windows.SystemParameters]::VirtualScreenTop + 4
        $bottomEdge = $topEdge + [Windows.SystemParameters]::VirtualScreenHeight - 80
        $script:cakeTo = [Math]::Max($topEdge,[Math]::Min($bottomEdge,$window.Top+100))
        $script:cakeFrom = [Math]::Max($topEdge,$script:cakeTo-100)
        $cake.Top = $script:cakeFrom
        $script:cakeBorn = $watch.ElapsedMilliseconds
        $script:cakeWindow = $cake
        $script:cakeDropping = $true
        $script:cakeWalking = [bool]$Walking
        $script:cakeStartX = $cake.Left
        $script:cakeEndX = if ($x -lt $window.Left) {
            [Math]::Max($leftEdge,$cake.Left-125)
        } else { [Math]::Min($rightEdge,$cake.Left+125) }
        if ([Math]::Abs($script:cakeEndX-$script:cakeStartX) -lt 12) {
            $script:cakeEndX = [Math]::Max($leftEdge,[Math]::Min($rightEdge,$cake.Left+80))
        }
        $cake.Show()
    } catch {
        if ($null -ne $script:cakeWindow) { $script:cakeWindow.Close() }
        [void][Windows.MessageBox]::Show(('蛋糕沒有掉下來：' + $_.Exception.Message),'貝貝豹')
    }
}
. (Join-Path $PSScriptRoot 'BaobaoAlchemy.ps1')
Read-BaobaoNotebook
. (Join-Path $PSScriptRoot 'BaobaoExperiment.ps1')
. (Join-Path $PSScriptRoot 'BaobaoSplit.ps1')
. (Join-Path $PSScriptRoot 'BaobaoJam.ps1')
. (Join-Path $PSScriptRoot 'BaobaoPetting.ps1')
. (Join-Path $PSScriptRoot 'BaobaoEdge.ps1')
$trayMenu = [Windows.Forms.ContextMenuStrip]::new()
$trayFeed = $trayMenu.Items.Add('餵食蛋糕')
$trayFeed.Add_Click({ Show-BaobaoCake })
$trayAlchemy = $trayMenu.Items.Add('做實驗')
$trayAlchemy.Add_Click({ Show-BaobaoExperiment })
$trayClean = $trayMenu.Items.Add('清理鍵盤')
$trayClean.Available = $false
$trayClean.Add_Click({ Show-BaobaoJamCloth })
$trayVoice = $trayMenu.Items.Add('點身體時播放語音')
$trayVoice.CheckOnClick = $true
$trayVoice.Checked = $true
$trayVoice.Add_Click({
    $script:voiceEnabled = $trayVoice.Checked
    if (-not $script:voiceEnabled) {
        if ($null -ne $script:voicePlayer) { $script:voicePlayer.Stop() }
        $script:interview.Until=0
        $script:interview.Count=0
    }
})
$exitItem = $trayMenu.Items.Add('退出貝貝豹')
$exitItem.Add_Click({ $window.Close() })
$tray = [Windows.Forms.NotifyIcon]::new()
$tray.Icon = $trayIcon
$tray.Text = '貝貝豹打字桌寵'
$tray.ContextMenuStrip = $trayMenu
$tray.Visible = $true
$petMenu = [Windows.Controls.ContextMenu]::new()
$petFeed = [Windows.Controls.MenuItem]::new()
$petFeed.Header = '餵食蛋糕'
$petFeed.Add_Click({ Show-BaobaoCake })
[void]$petMenu.Items.Add($petFeed)
$petAlchemy = [Windows.Controls.MenuItem]::new()
$petAlchemy.Header = '做實驗'
$petAlchemy.Add_Click({ Show-BaobaoExperiment })
[void]$petMenu.Items.Add($petAlchemy)
$petClean = [Windows.Controls.MenuItem]::new()
$petClean.Header = '清理鍵盤'
$petClean.Visibility = 'Collapsed'
$petClean.Add_Click({ Show-BaobaoJamCloth })
[void]$petMenu.Items.Add($petClean)
$petExit = [Windows.Controls.MenuItem]::new()
$petExit.Header = '退出貝貝豹'
$petExit.Add_Click({ $window.Close() })
[void]$petMenu.Items.Add($petExit)
$window.ContextMenu = $petMenu
$script:voiceEnabled = $true

$script:voiceIndex = -1
$script:voicePlayer = $null
$script:pressAnchor = $null
$script:pressOnBody = $false
$voiceFiles = @('morning.wav','evening.wav','night.wav')
$voiceHome = Join-Path $PSScriptRoot 'voice'
function Play-BaobaoVoice {
    if (-not $script:voiceEnabled) { return }
    $now = $watch.ElapsedMilliseconds
    $script:interview.Until=0
    $available = @($voiceFiles | ForEach-Object { Join-Path $voiceHome $_ } | Where-Object { Test-Path -LiteralPath $_ })
    if (!$available.Count) { return }
    try {
        if ($null -ne $script:voicePlayer) { $script:voicePlayer.Stop(); $script:voicePlayer.Dispose(); $script:voicePlayer=$null }
        $script:voiceIndex = ($script:voiceIndex + 1) % $available.Count
        $script:voicePlayer = [Media.SoundPlayer]::new($available[$script:voiceIndex])
        $script:voicePlayer.Load()
        $script:voicePlayer.Play()
        $length=switch -Exact ([IO.Path]::GetFileName($available[$script:voiceIndex])) {
            'morning.wav' { 3090 }
            'evening.wav' { 2990 }
            'night.wav' { 11360 }
            default { 3000 }
        }
        $script:interview.Until=$watch.ElapsedMilliseconds+$length
    } catch {
        if ($null -ne $script:voicePlayer) { $script:voicePlayer.Dispose(); $script:voicePlayer=$null }
    }
}
function Test-BaobaoDrag([Windows.Point]$start,[Windows.Point]$current) {
    return [Math]::Abs($current.X-$start.X) -ge [Windows.SystemParameters]::MinimumHorizontalDragDistance -or
           [Math]::Abs($current.Y-$start.Y) -ge [Windows.SystemParameters]::MinimumVerticalDragDistance
}
$window.add_PreviewMouseLeftButtonDown({
    param($sender,$e)
    if ($e.ChangedButton -ne 'Left') { return }
    $script:pressAnchor = $e.GetPosition($window)
    $script:pressOnBody = $artElement.IsMouseOver -and -not (Test-BaobaoHead ($e.GetPosition($artElement)))
    if (-not $window.CaptureMouse()) { $script:pressAnchor = $null }
})
$window.add_PreviewMouseMove({
    param($sender,$e)
    if ($null -eq $script:pressAnchor -or $e.LeftButton -ne 'Pressed') { return }
    if (-not (Test-BaobaoDrag $script:pressAnchor ($e.GetPosition($window)))) { return }
    $script:pressAnchor = $null
    $script:pressOnBody = $false
    $window.ReleaseMouseCapture()
    $e.Handled = $true
    try { $window.DragMove() } catch [InvalidOperationException] {}
})
$window.add_PreviewMouseLeftButtonUp({
    param($sender,$e)
    if ($null -eq $script:pressAnchor) { return }
    $fire = $script:pressOnBody -and -not (Test-BaobaoDrag $script:pressAnchor ($e.GetPosition($window)))
    $script:pressAnchor = $null
    $script:pressOnBody = $false
    $window.ReleaseMouseCapture()
    if ($fire) { On-BaobaoVoiceTap $watch.ElapsedMilliseconds }
})
$window.add_LostMouseCapture({ $script:pressAnchor = $null; $script:pressOnBody = $false })
$window.add_LocationChanged({ Move-BaobaoInterviewSign })

$window.add_KeyDown({ if ($_.Key -eq 'Escape') { $window.Close() } })
$screen = [Windows.SystemParameters]::WorkArea
$window.Left = $screen.Right - $window.Width - 20
$window.Top = $screen.Bottom - $window.Height - 22
$listener.add_Tapped([Action]{ $motion.Tap($watch.ElapsedMilliseconds) })
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(25)
$script:lastPose = -1
$timer.add_Tick({
    $pose = $motion.At($watch.ElapsedMilliseconds)
    $sleepNow = [BaobaoIdle]::ShouldSleep([BaobaoIdle]::Milliseconds())
    if ($sleepNow -ne $script:asleep) {
        $script:asleep = $sleepNow
        $awakeEyes.Visibility = if ($sleepNow) { 'Collapsed' } else { 'Visible' }
        $sleepEyes.Visibility = if ($sleepNow) { 'Visible' } else { 'Collapsed' }
        $sleepLabel.Opacity = if ($sleepNow) { 1 } else { 0 }
    }
    $gentlyRubbing=$false
    if($artElement.IsLoaded -and $window.IsVisible){
        $pos=[Windows.Forms.Cursor]::Position
        $pt=$artElement.PointFromScreen([Windows.Point]::new($pos.X,$pos.Y))
        $allowed=-not ($sleepNow -or $script:pressAnchor -or $script:split -or $script:jamHeld -or -not $artElement.IsMouseOver -or ($script:exp -and $script:exp.Stage -eq 'roll'))
        $gentlyRubbing=Update-BaobaoHeadStroke $pt $watch.ElapsedMilliseconds $allowed
    }
    $script:rub.Lean+=($script:rub.Aim-$script:rub.Lean)*.2
    $dip.X=$script:rub.Lean
    [Windows.Controls.Canvas]::SetLeft($eyeLayer,(5.0+$script:rub.Lean))
    $closed=$sleepNow -or $gentlyRubbing
    $awakeEyes.Visibility=if($closed){'Collapsed'}else{'Visible'}
    $sleepEyes.Visibility=if($closed){'Visible'}else{'Collapsed'}
    if (-not $sleepNow -and $eyeLayer.IsLoaded -and $window.IsVisible) {
        $p = [Windows.Forms.Cursor]::Position
        $local = $eyeLayer.PointFromScreen([Windows.Point]::new($p.X, $p.Y))
        $dx = $local.X - 107.7
        $dy = $local.Y - 92.5
        $span = 64.0 + [Math]::Sqrt($dx*$dx + $dy*$dy)
        $script:eyeX += (2.1*$dx/$span - $script:eyeX) * 0.28
        $script:eyeY += (1.2*$dy/$span - $script:eyeY) * 0.28
        [Windows.Controls.Canvas]::SetLeft($irisL, 79.2 + $script:eyeX)
        [Windows.Controls.Canvas]::SetLeft($irisR, 121.8 + $script:eyeX)
        [Windows.Controls.Canvas]::SetTop($irisL, 84.8 + $script:eyeY)
        [Windows.Controls.Canvas]::SetTop($irisR, 85.2 + $script:eyeY)
    }
    # Scale the body and its eye layers together; the keyboard stays on the desktop.
    $clock = $watch.ElapsedMilliseconds
    $elapsed = [Math]::Min(100.0, [Math]::Max(0.0, ($clock - $script:breathTime)))
    $script:breathTime = $clock
    $period = if ($sleepNow) { 5600.0 } else { 4200.0 }
    $depth = if ($sleepNow) { 0.028 } elseif ($pose -eq 1 -or $pose -eq 2) { 0.011 } else { 0.020 }
    $script:breathDepth += ($depth - $script:breathDepth) * 0.09
    $script:breathPhase = ($script:breathPhase + 2.0 * [Math]::PI * $elapsed / $period) % (2.0 * [Math]::PI)
    $amount = (1.0 - [Math]::Cos($script:breathPhase)) * 0.5 * $script:breathDepth
    $chestBreath.ScaleX = 1.0 + $amount * 0.32
    $eyeBreath.ScaleX = $chestBreath.ScaleX
    $chestBreath.ScaleY = 1.0 + $amount
    $eyeBreath.ScaleY = $chestBreath.ScaleY
    if ($script:cakeDropping -and $null -ne $script:cakeWindow) {
        $t = [Math]::Min(1.0,($watch.ElapsedMilliseconds - $script:cakeBorn) / 420.0)
        $script:cakeWindow.Top = $script:cakeFrom + ($script:cakeTo - $script:cakeFrom) * $t * $t
        if ($t -ge 1.0) { $script:cakeDropping = $false }
    } elseif ($script:cakeWalking -and $null -ne $script:cakeWindow) {
        $elapsed = [Math]::Max(0.0,($watch.ElapsedMilliseconds-$script:cakeBorn-420)/1000.0)
        $hop = Get-BaobaoCakeHop $elapsed $script:cakeStartX $script:cakeEndX
        $script:cakeWindow.Left = $hop.X
        $script:cakeWindow.Top = [Math]::Max(([Windows.SystemParameters]::VirtualScreenTop+4),($script:cakeTo+$hop.Y))
    }
    if ($script:snackUntil -gt 0) {
        $leftTime = $script:snackUntil - $watch.ElapsedMilliseconds
        $snackHeart.Opacity = [Math]::Max(0.0,[Math]::Min(1.0,$leftTime / 390.0))
        if ($leftTime -le 0) { $script:snackUntil = 0 }
    }
    Update-BaobaoExperiment $clock
    Update-BaobaoSplit $clock $pose
    Update-BaobaoJam $clock
    Update-BaobaoInterview $clock
    Update-BaobaoEdgeChase $clock
    if ($pose -eq $script:lastPose) { return }
    $script:lastPose = $pose
    [Windows.Controls.Canvas]::SetTop($left, $(if ($pose -eq 1) { 141 } elseif ($pose -eq 0) { 133 } else { 125 }))
    [Windows.Controls.Canvas]::SetTop($right, $(if ($pose -eq 2) { 141 } elseif ($pose -eq 0) { 133 } else { 125 }))
    $dip.Y = if ($pose -eq 0) { 7 } else { 0 }
    [Windows.Controls.Canvas]::SetTop($eyeLayer, [double]$dip.Y)
    $keys.Children[10].Background = if ($pose -eq 1) { $keyOn } else { $keyOff }
    $keys.Children[16].Background = if ($pose -eq 2) { $keyOn } else { $keyOff }
})
$window.add_SourceInitialized({
    try {
        $hostWindow = [Windows.PresentationSource]::FromVisual($window)
        $listener.Start($hostWindow)
        $timer.Start()
    } catch {
        [void][Windows.MessageBox]::Show("無法啟動打字感應：" + $_.Exception.Message, '貝貝豹')
        $window.Dispatcher.BeginInvoke([Action]{ $window.Close() }) | Out-Null
    }
})
try { [void]$window.ShowDialog() } finally {
    Stop-BaobaoEdgeChase
    Remove-BaobaoInterviewSign
    Stop-BaobaoJam
    Stop-BaobaoSplit
    Stop-BaobaoExperiment
    if ($null -ne $script:cakeWindow -and $script:cakeWindow.IsVisible) { $script:cakeWindow.Close() }
    $timer.Stop()
    if ($null -ne $script:voicePlayer) { $script:voicePlayer.Stop(); $script:voicePlayer.Dispose() }
    $listener.Dispose()
    $tray.Visible = $false
    $tray.Dispose()
    $trayMenu.Dispose()
    $trayIcon.Dispose()
}
