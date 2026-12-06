# Lenovo L1 BIOS Settings GUI (Read & Safe-Edit via root\wmi)
# Excludes password-related settings from modification for safety.

param(
    [switch]$HeadlessTest
)

$ErrorActionPreference = "Stop"

# Auto-elevate to Administrator if needed (skip in HeadlessTest)
if (-not $HeadlessTest) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
        exit
    }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Get-LenovoBiosData {
    $selInst = Get-CimInstance -Namespace root\wmi -ClassName Lenovo_GetBiosSelections
    $settings = Get-CimInstance -Namespace root\wmi -ClassName Lenovo_BiosSetting | Where-Object { $_.CurrentSetting }
    $list = New-Object System.Collections.Generic.List[PSObject]

    foreach ($s in $settings) {
        $parts = $s.CurrentSetting -split ',', 2
        if ($parts.Count -lt 2) { continue }
        $name = $parts[0].Trim()
        $current = $parts[1].Trim()
        $optsRaw = ($selInst | Invoke-CimMethod -MethodName GetBiosSelections -Arguments @{ Item = $name }).Selections
        $opts = @()
        if ($optsRaw) {
            $opts = $optsRaw -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
        }

        $isPassword = ($name -match 'Password')
        $isBootOrder = ($name -eq 'UEFI')
        $isLocked = (-not $isBootOrder -and $opts.Count -le 1)

        $status = if ($isPassword) {
            "Protected (Password)"
        } elseif ($isLocked) {
            "Locked (Read-Only)"
        } elseif ($isBootOrder) {
            "Editable (Order)"
        } else {
            "Editable"
        }

        $list.Add([PSCustomObject]@{
            Name       = $name
            Current    = $current
            Options    = $opts
            OptionsStr = ($opts -join ', ')
            Status     = $status
            Editable   = (-not $isPassword -and -not $isLocked)
        })
    }
    return $list
}

if ($HeadlessTest) {
    $data = Get-LenovoBiosData
    Write-Output "Loaded $($data.Count) BIOS settings."
    $editableCount = ($data | Where-Object { $_.Editable }).Count
    $protectedCount = ($data | Where-Object { $_.Status -like 'Protected*' }).Count
    $lockedCount = ($data | Where-Object { $_.Status -like 'Locked*' }).Count
    Write-Output "Editable: $editableCount | Protected (Password): $protectedCount | Locked: $lockedCount"
    exit 0
}

# Build WinForms UI
[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Text = "Lenovo L1 BIOS Settings (WMI)"
$form.Size = New-Object System.Drawing.Size(920, 620)
$form.MinimumSize = New-Object System.Drawing.Size(760, 480)
$form.StartPosition = "CenterScreen"
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

# Top Panel (Filter + Info)
$topPanel = New-Object System.Windows.Forms.Panel
$topPanel.Dock = "Top"
$topPanel.Height = 46
$topPanel.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 8)

$lblFilter = New-Object System.Windows.Forms.Label
$lblFilter.Text = "Filter:"
$lblFilter.AutoSize = $true
$lblFilter.Location = New-Object System.Drawing.Point(10, 12)

$txtFilter = New-Object System.Windows.Forms.TextBox
$txtFilter.Location = New-Object System.Drawing.Point(55, 9)
$txtFilter.Width = 260

$lblNote = New-Object System.Windows.Forms.Label
$lblNote.Text = "Password & 1-option settings are read-only. Changes apply after Save + Reboot."
$lblNote.ForeColor = [System.Drawing.Color]::DimGray
$lblNote.AutoSize = $true
$lblNote.Location = New-Object System.Drawing.Point(330, 12)

$topPanel.Controls.AddRange(@($lblFilter, $txtFilter, $lblNote))

# DataGridView
$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = "Fill"
$grid.AllowUserToAddRows = $false
$grid.AllowUserToDeleteRows = $false
$grid.RowHeadersVisible = $false
$grid.SelectionMode = "FullRowSelect"
$grid.AutoSizeColumnsMode = "Fill"
$grid.BackgroundColor = [System.Drawing.Color]::White
$grid.EditMode = "EditOnEnter"

$colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
$colName.HeaderText = "Setting"
$colName.ReadOnly = $true
$colName.FillWeight = 28

$colCurrent = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
$colCurrent.HeaderText = "Current Value"
$colCurrent.ReadOnly = $true
$colCurrent.FillWeight = 22

$colNew = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
$colNew.HeaderText = "New Value"
$colNew.FillWeight = 22

$colStatus = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
$colStatus.HeaderText = "Status"
$colStatus.ReadOnly = $true
$colStatus.FillWeight = 16

$colOpts = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
$colOpts.HeaderText = "Valid Options"
$colOpts.ReadOnly = $true
$colOpts.FillWeight = 26

$grid.Columns.AddRange(@($colName, $colCurrent, $colNew, $colStatus, $colOpts))

# Bottom Panel
$bottomPanel = New-Object System.Windows.Forms.Panel
$bottomPanel.Dock = "Bottom"
$bottomPanel.Height = 50

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "Ready."
$lblStatus.AutoSize = $true
$lblStatus.Location = New-Object System.Drawing.Point(12, 16)

$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Text = "Refresh"
$btnRefresh.Width = 95
$btnRefresh.Height = 30
$btnRefresh.Anchor = "Right,Top"
$btnRefresh.Location = New-Object System.Drawing.Point(565, 10)

$btnReset = New-Object System.Windows.Forms.Button
$btnReset.Text = "Reset Pending"
$btnReset.Width = 110
$btnReset.Height = 30
$btnReset.Anchor = "Right,Top"
$btnReset.Location = New-Object System.Drawing.Point(668, 10)

$btnApply = New-Object System.Windows.Forms.Button
$btnApply.Text = "Apply Changes"
$btnApply.Width = 115
$btnApply.Height = 30
$btnApply.Anchor = "Right,Top"
$btnApply.Location = New-Object System.Drawing.Point(786, 10)

$bottomPanel.Controls.AddRange(@($lblStatus, $btnRefresh, $btnReset, $btnApply))

$form.Controls.Add($grid)
$form.Controls.Add($topPanel)
$form.Controls.Add($bottomPanel)

$script:AllData = @()

function Populate-Grid {
    param([string]$Filter = "")
    $grid.Rows.Clear()
    $f = $Filter.Trim().ToLower()
    $shown = 0
    foreach ($item in $script:AllData) {
        if ($f -and ($item.Name.ToLower() -notlike "*$f*") -and ($item.Current.ToLower() -notlike "*$f*")) {
            continue
        }
        $idx = $grid.Rows.Add($item.Name, $item.Current, $item.Current, $item.Status, $item.OptionsStr)
        $row = $grid.Rows[$idx]
        $row.Tag = $item

        if ($item.Editable -and $item.Name -ne 'UEFI' -and $item.Options.Count -gt 1) {
            $combo = New-Object System.Windows.Forms.DataGridViewComboBoxCell
            foreach ($o in $item.Options) { [void]$combo.Items.Add($o) }
            if ($item.Options -contains $item.Current) {
                $combo.Value = $item.Current
            }
            $row.Cells[2] = $combo
        } elseif (-not $item.Editable) {
            $row.Cells[2].ReadOnly = $true
            $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Gray
            $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::WhiteSmoke
        }
        $shown++
    }
    $lblStatus.Text = "Showing $shown of $($script:AllData.Count) BIOS settings."
}

function Load-AllData {
    try {
        $script:AllData = Get-LenovoBiosData
        Populate-Grid -Filter $txtFilter.Text
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Failed to query Lenovo BIOS WMI: $($_.Exception.Message)", "Error", "OK", "Error")
    }
}

$txtFilter.Add_TextChanged({ Populate-Grid -Filter $txtFilter.Text })
$btnRefresh.Add_Click({ Load-AllData })
$btnReset.Add_Click({ Populate-Grid -Filter $txtFilter.Text })

$btnApply.Add_Click({
    $grid.EndEdit() | Out-Null
    $changes = @()
    foreach ($row in $grid.Rows) {
        $item = $row.Tag
        if (-not $item -or -not $item.Editable) { continue }
        $newVal = [string]$row.Cells[2].Value
        if ($newVal -ne $item.Current) {
            $changes += [PSCustomObject]@{ Name = $item.Name; Old = $item.Current; New = $newVal }
        }
    }

    if ($changes.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("No settings were changed.", "Info", "OK", "Information")
        return
    }

    $summary = ($changes | ForEach-Object { "- $($_.Name): $($_.Old) -> $($_.New)" }) -join "`n"
    $confirm = [System.Windows.Forms.MessageBox]::Show(
        "Apply the following BIOS changes?`n`n$summary`n`nA reboot may be required for changes to take effect.",
        "Confirm BIOS Changes",
        "YesNo",
        "Warning"
    )
    if ($confirm -ne "Yes") { return }

    try {
        $setInst = Get-CimInstance -Namespace root\wmi -ClassName Lenovo_SetBiosSetting
        $saveInst = Get-CimInstance -Namespace root\wmi -ClassName Lenovo_SaveBiosSettings
        $results = @()
        foreach ($c in $changes) {
            $res = ($setInst | Invoke-CimMethod -MethodName SetBiosSetting -Arguments @{ parameter = "$($c.Name),$($c.New)" }).return
            $results += "$($c.Name): $res"
        }
        $saveRes = ($saveInst | Invoke-CimMethod -MethodName SaveBiosSettings -Arguments @{ parameter = "" }).return
        $results += "SaveBiosSettings: $saveRes"

        [System.Windows.Forms.MessageBox]::Show(($results -join "`n"), "BIOS Update Result", "OK", "Information")
        Load-AllData
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Error applying BIOS settings: $($_.Exception.Message)", "Error", "OK", "Error")
    }
})

$form.Add_Shown({ Load-AllData })
[void]$form.ShowDialog()
