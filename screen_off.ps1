# Screen off (PC and bots keep running)
# 1) cover every monitor with a black full-screen window
# 2) then send the monitor power-off command (if it works, monitors sleep too)
# Move the mouse a lot / click / press a key to come back
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace W -Name U -MemberDefinition '[DllImport("user32.dll")] public static extern System.IntPtr SendMessage(System.IntPtr h, int m, System.IntPtr w, System.IntPtr l);'

$global:SO = @{
    Forms   = New-Object System.Collections.ArrayList
    Closing = $false
    Start   = $null
    Log     = Join-Path $PSScriptRoot 'last_run.log'
}
"start $(Get-Date -Format s)" | Out-File -Encoding utf8 $global:SO.Log

$global:SO.CloseAll = {
    param($reason)
    if ($global:SO.Closing) { return }
    $global:SO.Closing = $true
    "close: $reason $(Get-Date -Format s)" | Out-File -Append -Encoding utf8 $global:SO.Log
    [System.Windows.Forms.Cursor]::Show()
    [System.Windows.Forms.Application]::Exit()
}

Start-Sleep -Milliseconds 1000

foreach ($s in [System.Windows.Forms.Screen]::AllScreens) {
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.StartPosition = 'Manual'
    $f.Bounds = $s.Bounds
    $f.BackColor = [System.Drawing.Color]::Black
    $f.TopMost = $true
    $f.ShowInTaskbar = $false
    $f.KeyPreview = $true
    $f.Add_KeyDown({ & $global:SO.CloseAll 'key' })
    $f.Add_MouseDown({ & $global:SO.CloseAll 'click' })
    [void]$global:SO.Forms.Add($f)
}
"screens: $($global:SO.Forms.Count)" | Out-File -Append -Encoding utf8 $global:SO.Log

$global:SO.Main = $global:SO.Forms[0]
$global:SO.Main.Add_Shown({
    foreach ($other in ($global:SO.Forms | Select-Object -Skip 1)) { $other.Show() }
    $global:SO.Main.Activate()
    [System.Windows.Forms.Cursor]::Hide()
    $global:SO.Start = [System.Windows.Forms.Control]::MousePosition

    # after going black, ask the monitors to power off
    $global:SO.OffTimer = New-Object System.Windows.Forms.Timer
    $global:SO.OffTimer.Interval = 500
    $global:SO.OffTimer.Add_Tick({
        $global:SO.OffTimer.Stop()
        [W.U]::SendMessage($global:SO.Main.Handle, 0x0112, [System.IntPtr]0xF170, [System.IntPtr]2) | Out-Null
        $global:SO.Start = [System.Windows.Forms.Control]::MousePosition
        "monitor-off sent" | Out-File -Append -Encoding utf8 $global:SO.Log
    })
    $global:SO.OffTimer.Start()

    # come back when the mouse moves more than 30px
    $global:SO.Watch = New-Object System.Windows.Forms.Timer
    $global:SO.Watch.Interval = 200
    $global:SO.ShownAt = Get-Date
    $global:SO.Watch.Add_Tick({
        $p = [System.Windows.Forms.Control]::MousePosition
        # ignore mouse for the first 2s (hand still moving after the double-click)
        if (((Get-Date) - $global:SO.ShownAt).TotalSeconds -lt 2) { $global:SO.Start = $p; return }
        $st = $global:SO.Start
        if ($null -ne $st -and ([math]::Abs($p.X - $st.X) + [math]::Abs($p.Y - $st.Y)) -gt 30) {
            & $global:SO.CloseAll "mouse moved ($($st.X),$($st.Y))->($($p.X),$($p.Y))"
        }
    })
    $global:SO.Watch.Start()
})

[System.Windows.Forms.Application]::Run($global:SO.Main)

