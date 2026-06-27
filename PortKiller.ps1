# ============================================================
#  Next.js Port Killer  -  GUI tool for Windows
#  Check which process is holding a dev port and kill it.
#  No installs required: uses built-in .NET WinForms.
# ============================================================

# --- Hide the console window that launches this script ---
try {
    Add-Type -Name Win -Namespace Native -MemberDefinition '
        [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
        [DllImport("user32.dll")]   public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    ' -ErrorAction SilentlyContinue
    $hwnd = [Native.Win]::GetConsoleWindow()
    if ($hwnd -ne [IntPtr]::Zero) { [Native.Win]::ShowWindow($hwnd, 0) | Out-Null }  # 0 = SW_HIDE
} catch { }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ------------------------------------------------------------
#  Configuration -- port groups shown as checkboxes.
#  Tick which groups to include in a scan. Add/remove groups
#  or ports here to taste; the scan cost is the same.
# ------------------------------------------------------------
$script:PortGroups = @(
    [pscustomobject]@{ Name = 'Next.js / Node (3000-3005)'; Ports = @(3000,3001,3002,3003,3004,3005); Default = $true }
    [pscustomobject]@{ Name = 'Vite (5173-5174, 24678)';    Ports = @(5173,5174,24678);              Default = $true }
    [pscustomobject]@{ Name = 'Angular (4200)';             Ports = @(4200);                         Default = $true }
    [pscustomobject]@{ Name = 'Flask / .NET (5000-5001)';   Ports = @(5000,5001);                    Default = $true }
    [pscustomobject]@{ Name = 'Django / FastAPI (8000-8001)';Ports = @(8000,8001);                   Default = $true }
    [pscustomobject]@{ Name = 'webpack / HTTP (8080-8081)';  Ports = @(8080,8081);                    Default = $true }
    [pscustomobject]@{ Name = 'Storybook (6006)';           Ports = @(6006);                         Default = $true }
    [pscustomobject]@{ Name = 'Strapi / Sails (1337)';      Ports = @(1337);                         Default = $true }
    [pscustomobject]@{ Name = 'Misc (4000, 8888, 9000)';    Ports = @(4000,8888,9000);               Default = $true }
)

# ------------------------------------------------------------
#  Core logic
# ------------------------------------------------------------

function Get-PortProcesses {
    param([int[]]$Ports)

    $portSet = @{}
    foreach ($p in $Ports) { $portSet[[int]$p] = $true }

    # netstat is ~15x faster than Get-NetTCPConnection for this. Parse its output.
    $lines = netstat -ano 2>$null

    # One row per Port+PID (collapses duplicate IPv4/IPv6 listeners).
    $pairs = [ordered]@{}
    foreach ($line in $lines) {
        $parts = -split $line                       # split on whitespace, drop blanks
        if ($parts.Count -lt 4) { continue }
        if ($parts[0] -ne 'TCP') { continue }
        # A listener has foreign address port 0 (e.g. 0.0.0.0:0 / [::]:0).
        # This is locale-independent, unlike matching the "LISTENING" word.
        if ($parts[2] -notmatch ':0$') { continue }
        $local  = $parts[1]
        $procId = [int]$parts[$parts.Count - 1]
        if ($procId -le 0) { continue }
        $idx = $local.LastIndexOf(':')
        if ($idx -lt 0) { continue }
        $port = 0
        if (-not [int]::TryParse($local.Substring($idx + 1), [ref]$port)) { continue }
        if (-not $portSet.ContainsKey($port)) { continue }
        $key = "$port|$procId"
        if (-not $pairs.Contains($key)) {
            $pairs[$key] = [PSCustomObject]@{ Port = $port; PID = $procId }
        }
    }
    if ($pairs.Count -eq 0) { return @() }

    $rows = @()
    foreach ($pp in $pairs.Values) {
        $proc = Get-Process -Id $pp.PID -ErrorAction SilentlyContinue
        $name = if ($proc) { $proc.ProcessName } else { 'unknown' }
        $path = if ($proc -and $proc.Path) { $proc.Path } else { '' }
        $rows += [PSCustomObject]@{
            Port    = $pp.Port
            PID     = $pp.PID
            Process = $name
            Command = $path
        }
    }
    $rows | Sort-Object Port, PID
}

# ------------------------------------------------------------
#  UI
# ------------------------------------------------------------

$form              = New-Object System.Windows.Forms.Form
$form.Text         = 'Next.js Port Killer'
$form.Size         = New-Object System.Drawing.Size(640, 600)
$form.MinimumSize  = New-Object System.Drawing.Size(560, 540)
$form.StartPosition = 'CenterScreen'
$form.Font         = New-Object System.Drawing.Font('Segoe UI', 9)
$form.BackColor    = [System.Drawing.Color]::FromArgb(245, 246, 248)

# ---- Top control row -------------------------------------------------
$lblPort = New-Object System.Windows.Forms.Label
$lblPort.Text     = 'Port:'
$lblPort.AutoSize = $true
$lblPort.Location = New-Object System.Drawing.Point(14, 18)
$form.Controls.Add($lblPort)

$txtPort = New-Object System.Windows.Forms.TextBox
$txtPort.Text     = '3000'
$txtPort.Location = New-Object System.Drawing.Point(56, 14)
$txtPort.Size     = New-Object System.Drawing.Size(70, 24)
$form.Controls.Add($txtPort)

$btnCheck = New-Object System.Windows.Forms.Button
$btnCheck.Text     = 'Check Port'
$btnCheck.Location = New-Object System.Drawing.Point(135, 13)
$btnCheck.Size     = New-Object System.Drawing.Size(95, 26)
$form.Controls.Add($btnCheck)

$btnKillPort = New-Object System.Windows.Forms.Button
$btnKillPort.Text      = 'Kill This Port'
$btnKillPort.Location  = New-Object System.Drawing.Point(236, 13)
$btnKillPort.Size      = New-Object System.Drawing.Size(100, 26)
$btnKillPort.BackColor = [System.Drawing.Color]::FromArgb(220, 53, 69)
$btnKillPort.ForeColor = [System.Drawing.Color]::White
$btnKillPort.FlatStyle = 'Flat'
$form.Controls.Add($btnKillPort)

# ---- Port-group filter -----------------------------------------------
$grp = New-Object System.Windows.Forms.GroupBox
$grp.Text     = 'Ports to scan'
$grp.Location = New-Object System.Drawing.Point(14, 48)
$grp.Size     = New-Object System.Drawing.Size(596, 138)
$grp.Anchor   = 'Top, Left, Right'
$form.Controls.Add($grp)

# Build one checkbox per port group (3 columns).
$script:GroupChecks = @()
for ($i = 0; $i -lt $script:PortGroups.Count; $i++) {
    $g  = $script:PortGroups[$i]
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Text     = $g.Name
    $cb.Checked  = $g.Default
    $cb.AutoSize = $false
    $col = $i % 3
    $row = [math]::Floor($i / 3)
    $cb.Location = New-Object System.Drawing.Point((12 + $col * 192), (24 + $row * 24))
    $cb.Size     = New-Object System.Drawing.Size(188, 22)
    $cb.Tag      = $g.Ports
    $grp.Controls.Add($cb)
    $script:GroupChecks += $cb
}

$btnScan = New-Object System.Windows.Forms.Button
$btnScan.Text      = 'Scan Selected'
$btnScan.Location  = New-Object System.Drawing.Point(12, 102)
$btnScan.Size      = New-Object System.Drawing.Size(120, 26)
$btnScan.BackColor = [System.Drawing.Color]::FromArgb(13, 110, 253)
$btnScan.ForeColor = [System.Drawing.Color]::White
$btnScan.FlatStyle = 'Flat'
$grp.Controls.Add($btnScan)

$btnAll = New-Object System.Windows.Forms.Button
$btnAll.Text     = 'All'
$btnAll.Location = New-Object System.Drawing.Point(140, 102)
$btnAll.Size     = New-Object System.Drawing.Size(50, 26)
$grp.Controls.Add($btnAll)

$btnNone = New-Object System.Windows.Forms.Button
$btnNone.Text     = 'None'
$btnNone.Location = New-Object System.Drawing.Point(196, 102)
$btnNone.Size     = New-Object System.Drawing.Size(55, 26)
$grp.Controls.Add($btnNone)

# ---- Results list ----------------------------------------------------
$list = New-Object System.Windows.Forms.ListView
$list.Location      = New-Object System.Drawing.Point(14, 194)
$list.Size          = New-Object System.Drawing.Size(596, 292)
$list.Anchor        = 'Top, Bottom, Left, Right'
$list.View          = 'Details'
$list.FullRowSelect = $true
$list.GridLines     = $true
$list.CheckBoxes    = $true
$list.MultiSelect   = $true
$list.BackColor     = [System.Drawing.Color]::White
[void]$list.Columns.Add('Port', 70)
[void]$list.Columns.Add('PID', 70)
[void]$list.Columns.Add('Process', 110)
[void]$list.Columns.Add('Command / Path', 330)
$form.Controls.Add($list)

# ---- Bottom button row ----------------------------------------------
$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Text     = 'Refresh'
$btnRefresh.Location = New-Object System.Drawing.Point(14, 494)
$btnRefresh.Size     = New-Object System.Drawing.Size(90, 28)
$btnRefresh.Anchor   = 'Bottom, Left'
$form.Controls.Add($btnRefresh)

$btnKillChecked = New-Object System.Windows.Forms.Button
$btnKillChecked.Text      = 'Kill Checked'
$btnKillChecked.Location  = New-Object System.Drawing.Point(110, 494)
$btnKillChecked.Size      = New-Object System.Drawing.Size(110, 28)
$btnKillChecked.Anchor    = 'Bottom, Left'
$btnKillChecked.BackColor = [System.Drawing.Color]::FromArgb(220, 53, 69)
$btnKillChecked.ForeColor = [System.Drawing.Color]::White
$btnKillChecked.FlatStyle = 'Flat'
$form.Controls.Add($btnKillChecked)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text      = 'Ready.'
$lblStatus.AutoSize  = $false
$lblStatus.Location  = New-Object System.Drawing.Point(232, 494)
$lblStatus.Size      = New-Object System.Drawing.Size(378, 28)
$lblStatus.Anchor    = 'Bottom, Left, Right'
$lblStatus.TextAlign = 'MiddleLeft'
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
$form.Controls.Add($lblStatus)

# ------------------------------------------------------------
#  Behaviour
# ------------------------------------------------------------

function Set-Status {
    param([string]$Text, [string]$Kind = 'info')
    $lblStatus.Text = $Text
    switch ($Kind) {
        'ok'    { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(25, 135, 84) }
        'error' { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(200, 35, 51) }
        default { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(60, 60, 60) }
    }
    $lblStatus.Refresh()
}

function Populate-List {
    param([int[]]$Ports)
    $label = if ($Ports.Count -le 6) { "port(s) $($Ports -join ', ')" } else { "$($Ports.Count) selected ports" }
    $form.Cursor = 'WaitCursor'
    Set-Status "Scanning $label ..."
    $list.Items.Clear()
    $rows = Get-PortProcesses -Ports $Ports
    foreach ($r in $rows) {
        $item = New-Object System.Windows.Forms.ListViewItem([string]$r.Port)
        [void]$item.SubItems.Add([string]$r.PID)
        [void]$item.SubItems.Add($r.Process)
        [void]$item.SubItems.Add($r.Command)
        $item.Tag = $r.PID
        if ($r.Process -eq 'node') { $item.ForeColor = [System.Drawing.Color]::FromArgb(13, 110, 253) }
        [void]$list.Items.Add($item)
    }
    $form.Cursor = 'Default'
    if ($rows.Count -eq 0) {
        Set-Status "Nothing listening on $label.  (All free to use.)" 'ok'
    } else {
        Set-Status "Found $($rows.Count) listening process(es). Check the rows you want, then 'Kill Checked'."
    }
}

function Kill-Pids {
    param([int[]]$Pids)
    $Pids = $Pids | Sort-Object -Unique
    if ($Pids.Count -eq 0) { Set-Status 'Nothing selected to kill.' 'error'; return }
    $killed = 0; $failed = @()
    foreach ($procId in $Pids) {
        if ($procId -eq $PID) { continue }  # never kill ourselves
        try {
            Stop-Process -Id $procId -Force -ErrorAction Stop
            $killed++
        } catch {
            $failed += $procId
        }
    }
    if ($failed.Count -gt 0) {
        Set-Status "Killed $killed. Failed PID(s): $($failed -join ', ') (may need admin / already gone)." 'error'
    } else {
        Set-Status "Killed $killed process(es)." 'ok'
    }
}

function Parse-Port {
    $p = 0
    if ([int]::TryParse($txtPort.Text.Trim(), [ref]$p) -and $p -ge 1 -and $p -le 65535) { return $p }
    Set-Status 'Enter a valid port number (1-65535).' 'error'
    return $null
}

function Get-SelectedPorts {
    $sel = @()
    foreach ($cb in $script:GroupChecks) { if ($cb.Checked) { $sel += $cb.Tag } }
    @($sel | Sort-Object -Unique)
}

$btnCheck.Add_Click({
    $p = Parse-Port
    if ($p) { Populate-List -Ports @($p) }
})

$btnKillPort.Add_Click({
    $p = Parse-Port
    if (-not $p) { return }
    $rows = Get-PortProcesses -Ports @($p)
    if ($rows.Count -eq 0) { Set-Status "Nothing is listening on port $p." 'ok'; return }
    Kill-Pids -Pids @($rows.PID)
    Populate-List -Ports @($p)
})

$btnScan.Add_Click({
    $ports = Get-SelectedPorts
    if ($ports.Count -eq 0) { Set-Status 'Tick at least one port group to scan.' 'error'; return }
    Populate-List -Ports $ports
})

$btnAll.Add_Click({  foreach ($cb in $script:GroupChecks) { $cb.Checked = $true } })
$btnNone.Add_Click({ foreach ($cb in $script:GroupChecks) { $cb.Checked = $false } })

$btnRefresh.Add_Click({
    if ($list.Items.Count -gt 0) {
        $ports = @($list.Items | ForEach-Object { [int]$_.SubItems[0].Text } | Sort-Object -Unique)
        Populate-List -Ports $ports
    } else {
        $ports = Get-SelectedPorts
        if ($ports.Count -eq 0) { Set-Status 'Tick at least one port group to scan.' 'error'; return }
        Populate-List -Ports $ports
    }
})

$btnKillChecked.Add_Click({
    $pids = @()
    foreach ($item in $list.CheckedItems) { $pids += [int]$item.Tag }
    if ($pids.Count -eq 0) { Set-Status 'Tick the checkbox on at least one row first.' 'error'; return }
    Kill-Pids -Pids $pids
    # rescan whatever ports were shown
    $ports = @($list.Items | ForEach-Object { [int]$_.SubItems[0].Text } | Sort-Object -Unique)
    Populate-List -Ports $ports
})

# Enter key in the port box = Check
$txtPort.Add_KeyDown({
    if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; $btnCheck.PerformClick() }
})

# Initial scan on open (uses the default-checked groups)
$form.Add_Shown({ $form.Activate(); Populate-List -Ports (Get-SelectedPorts) })

[void]$form.ShowDialog()
