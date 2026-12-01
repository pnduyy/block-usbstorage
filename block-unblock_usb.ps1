#Requires -Version 5.1
#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Block or unblock USB storage for the whole machine (USBSTOR + UASPStor drivers).
.DESCRIPTION
    New-LenovoUser.ps1 disables the USB mass storage drivers so that USB disks reporting as
    Fixed (SSD/HDD enclosures) are blocked too. That also blocks admins. Use this script to
    unblock USB storage temporarily and block it again when done.

    Block   = Start 4 (disabled) for USBSTOR and UASPStor.
    Unblock = Start 3 (default, load on demand).
    The per-user RemovableStorageDevices policy in the user's HKCU is not touched.

    Changes take effect after re-plugging the USB device (or restarting).
    Run with no parameter for the menu, or pass -Action.
.PARAMETER Action
    Block, Unblock or Status. Omit to show the menu.
.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\block-unblock_usb.ps1
.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\block-unblock_usb.ps1 -Action Unblock
#>

[CmdletBinding()]
param(
    [ValidateSet('Block', 'Unblock', 'Status')]
    [string]$Action
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$UsbServices = @('USBSTOR', 'UASPStor')
$StartOn     = 3
$StartOff    = 4
$LineWidth   = 62
# Menu mode when -Action is omitted; read here because $PSBoundParameters is per function
$UseMenu     = -not $PSBoundParameters.ContainsKey('Action')

# ======================= TUI =======================

function Write-Line {
    param(
        [string]$Char = '=',
        [ConsoleColor]$Color = 'DarkCyan'
    )
    Write-Host ($Char * $LineWidth) -ForegroundColor $Color
}

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host " >> $Title" -ForegroundColor Yellow
    Write-Line -Char '-' -Color DarkGray
}

function Write-Field {
    param(
        [string]$Label,
        [string]$Value,
        [ConsoleColor]$Color = 'White'
    )
    Write-Host ('   {0,-17}: ' -f $Label) -NoNewline -ForegroundColor Gray
    Write-Host $Value -ForegroundColor $Color
}

function Write-Note {
    param(
        [string]$Text,
        [ValidateSet('Info', 'Warn', 'Error')]
        [string]$Level = 'Info'
    )
    switch ($Level) {
        'Info'  { Write-Host "   (i) $Text" -ForegroundColor Cyan }
        'Warn'  { Write-Host "   (!) $Text" -ForegroundColor Yellow }
        'Error' { Write-Host "   (x) $Text" -ForegroundColor Red }
    }
}

function Wait-Exit {
    # Only pause when the menu was used; -Action runs stay scriptable
    if ([Environment]::UserInteractive -and $UseMenu) {
        Write-Host ''
        Write-Host '   Press Enter to exit...' -NoNewline -ForegroundColor DarkGray
        [void](Read-Host)
    }
}

# ===================== USB drivers =====================

function Get-UsbStorageState {
    # Returns Blocked, Unblocked or Mixed, based on the services that exist on this machine
    $values = @(
        foreach ($service in $UsbServices) {
            $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
            if (Test-Path -Path $key) { (Get-ItemProperty -Path $key -Name Start).Start }
        }
    )
    if ($values.Count -eq 0) { throw 'Neither USBSTOR nor UASPStor exists on this machine.' }
    if (@($values | Where-Object { $_ -ne $StartOff }).Count -eq 0) { return 'Blocked' }
    if (@($values | Where-Object { $_ -eq $StartOff }).Count -eq 0) { return 'Unblocked' }
    return 'Mixed'
}

function Show-UsbStorageStatus {
    Write-Section 'CURRENT STATUS'
    foreach ($service in $UsbServices) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
        if (-not (Test-Path -Path $key)) {
            Write-Field -Label $service -Value 'not present' -Color DarkGray
            continue
        }
        $start = (Get-ItemProperty -Path $key -Name Start).Start
        if ($start -eq $StartOff) {
            Write-Field -Label $service -Value "Blocked (Start=$start)" -Color Red
        }
        else {
            Write-Field -Label $service -Value "Unblocked (Start=$start)" -Color Green
        }
    }

    $state = Get-UsbStorageState
    switch ($state) {
        'Blocked'   { $color = 'Red' }
        'Unblocked' { $color = 'Green' }
        default     { $color = 'Yellow' }
    }
    Write-Field -Label 'USB storage' -Value $state -Color $color
}

function Set-UsbStorageStart {
    param([int]$Value)

    foreach ($service in $UsbServices) {
        $key = "HKLM\SYSTEM\CurrentControlSet\Services\$service"
        # Do not create a service key that does not exist on this Windows build
        if (-not (Test-Path -Path "Registry::$key")) { continue }
        & reg.exe add $key /v Start /t REG_DWORD /d $Value /f | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to write registry value: $key\Start"
        }
    }
}

function Invoke-UsbAction {
    param([string]$Name)

    switch ($Name) {
        'Block' {
            Set-UsbStorageStart -Value $StartOff
            Write-Note -Text 'USB storage blocked for every account.'
            Write-Note -Text 'A USB disk that is plugged in now keeps working until it is re-plugged or the machine restarts.' -Level Warn
        }
        'Unblock' {
            Set-UsbStorageStart -Value $StartOn
            Write-Note -Text 'USB storage unblocked. Re-plug the USB device to use it.'
            Write-Note -Text 'While unblocked, standard users can use USB SSD/HDD enclosures too. Block again when done.' -Level Warn
        }
    }
    Show-UsbStorageStatus
}

function Read-MenuChoice {
    param([string]$State)

    # Offer only the opposite of the current state; Mixed offers both
    $options = [ordered]@{}
    if ($State -ne 'Blocked')   { $options['B'] = 'Block' }
    if ($State -ne 'Unblocked') { $options['U'] = 'Unblock' }
    $options['Q'] = 'Quit'

    $menu = ($options.Keys | ForEach-Object { "[$_] $($options[$_])" }) -join '   '
    $keys = @($options.Keys)

    while ($true) {
        Write-Host ''
        Write-Host "   $menu" -ForegroundColor White
        Write-Host '   Choice: ' -NoNewline -ForegroundColor Cyan
        $answer = "$(Read-Host)".Trim().ToUpperInvariant()
        if ($keys -contains $answer) { return $options[$answer] }
        Write-Note -Text "Please choose $($keys -join ', ')." -Level Error
    }
}

# ======================= Main =======================

try {
    if (-not $UseMenu) {
        if ($Action -eq 'Status') { Show-UsbStorageStatus } else { Invoke-UsbAction -Name $Action }
    }
    else {
        $Host.UI.RawUI.WindowTitle = 'Block / unblock USB storage'
        Clear-Host
        Write-Line
        Write-Host '   BLOCK / UNBLOCK USB STORAGE (whole machine)' -ForegroundColor White
        Write-Host '   USBSTOR + UASPStor  |  Mouse/keyboard not affected' -ForegroundColor Gray
        Write-Line
        Show-UsbStorageStatus

        $choice = Read-MenuChoice -State (Get-UsbStorageState)
        if ($choice -eq 'Quit') {
            Write-Note -Text 'Nothing was changed.'
        }
        else {
            Invoke-UsbAction -Name $choice
        }
    }
    Wait-Exit
}
catch {
    Write-Host ''
    Write-Note -Text $_.Exception.Message -Level Error
    Wait-Exit
    exit 1
}
