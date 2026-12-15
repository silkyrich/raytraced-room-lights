# Windows notification area controls for the Rust Room Lights app.
param(
    [string]$Reader,
    [string]$ConfigDir,
    [string]$Godot = "",
    [switch]$SelfTest,
    [ValidateSet('off','demo','orbit','doom','hl1','quake','remix')]
    [string]$InitialMode = 'off'
)
$ErrorActionPreference = 'Stop'
if (!$Reader) { $Reader = "$PSScriptRoot\target\release\room-lights.exe" }
if (!$ConfigDir) { $ConfigDir = $PSScriptRoot }
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$Reader = (Resolve-Path -LiteralPath $Reader).Path
$ConfigDir = (Resolve-Path -LiteralPath $ConfigDir).Path
$created = $false
$lockName = if ($SelfTest) {'Local\RoomLightsTrayTest'} else {'Local\RoomLightsTray'}
$lock = [Threading.Mutex]::new($true,$lockName,[ref]$created)
$gameSignals = @{}
if (!$created) {
    $lock.Dispose()
    if ($InitialMode -in 'doom','hl1','quake') {
        $signal = [Threading.EventWaitHandle]::OpenExisting("$lockName.$InitialMode")
        try { [void]$signal.Set() } finally { $signal.Dispose() }
    }
    return
}
foreach ($game in 'doom','hl1','quake') {
    $gameSignals[$game] = [Threading.EventWaitHandle]::new($false,'AutoReset',"$lockName.$game")
}
$script:child = $null
$script:pending = ''
$script:mode = ''
$script:exitRequested = $false
$script:closing = $false
$script:line = $null
$script:problem = ''
$script:failed = $false
$script:lab = $null
$script:status = 'Off'
$labels = [ordered]@{orbit='Three orbs';demo='Light Lab';doom='Doom RT';hl1='Half-Life RT';quake='Quake II RTX';remix='RTX Remix'}
$icon = [Windows.Forms.NotifyIcon]::new()
$picture = [Drawing.Bitmap]::new(64,64)
$graphics = [Drawing.Graphics]::FromImage($picture)
$graphics.SmoothingMode = 'AntiAlias'
$graphics.FillEllipse([Drawing.Brushes]::MidnightBlue,0,0,64,64)
$graphics.FillEllipse([Drawing.Brushes]::DeepSkyBlue,20,4,24,24)
$graphics.FillEllipse([Drawing.Brushes]::HotPink,5,31,24,24)
$graphics.FillEllipse([Drawing.Brushes]::Orange,35,31,24,24)
$icon.Icon = [Drawing.Icon]::FromHandle($picture.GetHicon())
$menu = [Windows.Forms.ContextMenuStrip]::new()
$heading = $menu.Items.Add('Room Lights')
$heading.Enabled = $false
$buttons = @{}
function Set-RoomStatus([string]$message) {
    $script:status = $message
    $heading.Text = "Room Lights   /   $message"
    $icon.Text = "Room Lights - $message"
    foreach ($item in $buttons.Values) { $item.Checked = ($item.Tag -eq $script:mode) }
}
function Show-RoomFailure([string]$message) {
    $script:failed = $true
    $script:mode = ''
    Set-RoomStatus 'Stopped'
    $icon.ShowBalloonTip(5000,'Room Lights',$message,[Windows.Forms.ToolTipIcon]::Warning)
}
function Start-RoomMode([string]$id) {
    $script:pending = ''
    $script:problem = ''
    if ($id -eq '') { Set-RoomStatus 'Off'; return }
    if ($id -eq 'demo' -and $Godot -and (!$script:lab -or $script:lab.HasExited)) {
        $script:lab = Start-Process -FilePath $Godot -ArgumentList ('--path "' + $PSScriptRoot + '\demo"') -PassThru
    }
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $Reader
    $info.WorkingDirectory = $ConfigDir
    $info.Arguments = if ($SelfTest) {$id} else {"$id --live"}
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardError = $true
    $info.EnvironmentVariables['ROOM_LIGHTS_TRAY'] = '1'
    $script:child = [Diagnostics.Process]::Start($info)
    $script:line = $script:child.StandardError.ReadLineAsync()
    $script:mode = $id
    Set-RoomStatus ("Waiting for " + $labels[$id])
}
function Select-RoomMode([string]$id) {
    if ($script:exitRequested) { $id = '' }
    if ($script:child -and !$script:child.HasExited -and !$script:closing -and $id -eq $script:mode) { return }
    $script:pending = $id
    if (!$script:child) { Start-RoomMode $id; return }
    if ($script:closing -or $script:child.HasExited) { return }
    $script:child.StandardInput.Close()
    $script:closing = $true
    Set-RoomStatus 'Releasing lights'
}
function Update-RoomTray {
    foreach ($game in $gameSignals.Keys) {
        if ($gameSignals[$game].WaitOne(0)) { Select-RoomMode $game }
    }
    if ($script:child) {
        while ($script:line -and $script:line.IsCompleted) {
            $text = $script:line.Result
            if ($null -eq $text) { $script:line = $null; break }
            if ($text.StartsWith('Streaming ')) {Set-RoomStatus $labels[$script:mode]}
            else { $script:problem = $text }
            $script:line = $script:child.StandardError.ReadLineAsync()
        }
        if ($script:child.HasExited -and !$script:line) {
            $code = $script:child.ExitCode
            $script:child.Dispose()
            $script:child = $null
            $script:mode = ''
            $script:closing = $false
            if ($code -ne 0) {
                $script:pending = ''
                Show-RoomFailure ("Reader exited. " + $script:problem)
            } else { Start-RoomMode $script:pending }
        }
    }
    if ($script:exitRequested -and !$script:child) { [Windows.Forms.Application]::ExitThread() }
}
function Add-RoomItem([string]$id,[string]$caption) {
    $item = $menu.Items.Add($caption)
    $item.Tag = $id
    $buttons[$id] = $item
    $item.add_Click({
        param($sender,$eventArgs)
        try { Select-RoomMode $sender.Tag } catch { Show-RoomFailure $_.Exception.Message }
    })
}
Add-RoomItem '' 'Off - release Hue'
[void]$menu.Items.Add('-')
foreach ($id in $labels.Keys) { Add-RoomItem $id $labels[$id] }
[void]$menu.Items.Add('-')
$quit = $menu.Items.Add('Exit Room Lights')
$quit.add_Click({
    $script:exitRequested = $true
    try { Select-RoomMode '' } catch { $script:exitRequested = $false; Show-RoomFailure $_.Exception.Message }
})
$icon.ContextMenuStrip = $menu
$icon.add_MouseClick({param($sender,$eventArgs)
    if ($eventArgs.Button -eq [Windows.Forms.MouseButtons]::Left) { $menu.Show([Windows.Forms.Cursor]::Position) }
})
$timer = [Windows.Forms.Timer]::new()
$timer.Interval = 150
$timer.add_Tick({try { Update-RoomTray } catch { Show-RoomFailure $_.Exception.Message }})
try {
    Set-RoomStatus 'Off'
    if ($SelfTest) {
        foreach ($id in 'orbit','hl1','doom','quake','') {
            if ($gameSignals.ContainsKey($id)) {
                $signal = [Threading.EventWaitHandle]::OpenExisting("$lockName.$id")
                try { [void]$signal.Set() } finally { $signal.Dispose() }
            } else { $buttons[$id].PerformClick() }
            for ($i=0;$i -lt 60;$i++) {
                Start-Sleep -Milliseconds 50
                Update-RoomTray
                if (!$script:closing -and $script:mode -eq $id) { break }
            }
            if ($script:failed -or $script:closing -or $script:mode -ne $id -or ($script:child -and $script:child.HasExited)) {throw "Tray test failed at $id"}
            Write-Output $script:status
        }
    } else {
        $icon.Visible = $true
        if ($InitialMode -ne 'off') { Start-RoomMode $InitialMode }
        $timer.Start()
        [Windows.Forms.Application]::Run()
    }
} finally {
    if ($script:child -and !$script:child.HasExited) { $script:child.StandardInput.Close() }
    $timer.Dispose()
    $icon.Visible = $false
    $icon.Dispose()
    $menu.Dispose()
    $graphics.Dispose()
    $picture.Dispose()
    foreach ($signal in $gameSignals.Values) { $signal.Dispose() }
    $lock.ReleaseMutex()
    $lock.Dispose()
}
