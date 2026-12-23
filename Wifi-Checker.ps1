param(
    [string]$PingHost = "8.8.8.8",
    [string]$DnsName = "www.google.com",
    [int]$PingCount = 4
)

$ErrorActionPreference = "SilentlyContinue"

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host "== $Title ==" -ForegroundColor Cyan
}

function Write-Result {
    param(
        [string]$Name,
        [string]$Value,
        [string]$Status = "Info"
    )

    $color = switch ($Status) {
        "OK" { "Green" }
        "Warn" { "Yellow" }
        "Fail" { "Red" }
        default { "White" }
    }

    Write-Host ("{0,-24} {1}" -f "${Name}:", $Value) -ForegroundColor $color
}

function Get-NetshWifiDetails {
    $output = netsh wlan show interfaces 2>$null
    if (-not $output) {
        return $null
    }

    $details = @{}
    foreach ($line in $output) {
        if ($line -match "^\s*([^:]+?)\s*:\s*(.+?)\s*$") {
            $details[$matches[1].Trim()] = $matches[2].Trim()
        }
    }

    return $details
}

function Test-Ping {
    param(
        [string]$Target,
        [int]$Count
    )

    $reply = Test-Connection -ComputerName $Target -Count $Count -ErrorAction SilentlyContinue
    if (-not $reply) {
        return [pscustomobject]@{
            Success = $false
            AverageMs = $null
            LossPercent = 100
        }
    }

    $received = @($reply).Count
    $loss = [math]::Round((($Count - $received) / $Count) * 100, 0)
    $avg = [math]::Round((@($reply) | Measure-Object -Property ResponseTime -Average).Average, 0)

    return [pscustomobject]@{
        Success = $true
        AverageMs = $avg
        LossPercent = $loss
    }
}

$wifi = Get-NetshWifiDetails
$adapter = Get-NetAdapter |
    Where-Object { $_.Status -eq "Up" -and ($_.Name -match "Wi-?Fi|Wireless|WLAN" -or $_.InterfaceDescription -match "Wi-?Fi|Wireless|WLAN") } |
    Select-Object -First 1

Write-Host "Wi-Fi Checker" -ForegroundColor Magenta
Write-Host ("Run time: {0}" -f (Get-Date))

Write-Section "Connection"
if ($wifi -and $wifi["State"] -eq "connected") {
    Write-Result "State" $wifi["State"] "OK"
    Write-Result "SSID" $wifi["SSID"] "OK"
    Write-Result "Signal" $wifi["Signal"] $(if (($wifi["Signal"] -replace "%", "") -as [int] -ge 60) { "OK" } else { "Warn" })
    Write-Result "Radio type" $wifi["Radio type"]
    Write-Result "Channel" $wifi["Channel"]
    Write-Result "Receive rate" ($wifi["Receive rate (Mbps)"] + " Mbps")
    Write-Result "Transmit rate" ($wifi["Transmit rate (Mbps)"] + " Mbps")
} elseif ($wifi) {
    Write-Result "State" $wifi["State"] "Fail"
} else {
    Write-Result "Wi-Fi interface" "No wireless interface details found" "Fail"
}

Write-Section "Adapter"
if ($adapter) {
    Write-Result "Adapter" $adapter.Name "OK"
    Write-Result "Description" $adapter.InterfaceDescription
    Write-Result "Link speed" $adapter.LinkSpeed

    $ipConfig = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex
    $ipv4 = $ipConfig.IPv4Address.IPAddress -join ", "
    $gateway = $ipConfig.IPv4DefaultGateway.NextHop
    $dnsServers = (Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4).ServerAddresses -join ", "

    Write-Result "IPv4 address" $(if ($ipv4) { $ipv4 } else { "Not assigned" }) $(if ($ipv4) { "OK" } else { "Fail" })
    Write-Result "Gateway" $(if ($gateway) { $gateway } else { "Not found" }) $(if ($gateway) { "OK" } else { "Warn" })
    Write-Result "DNS servers" $(if ($dnsServers) { $dnsServers } else { "Not found" }) $(if ($dnsServers) { "OK" } else { "Warn" })
} else {
    Write-Result "Active Wi-Fi adapter" "Not found" "Fail"
}

Write-Section "Connectivity"
if ($gateway) {
    $gatewayPing = Test-Ping -Target $gateway -Count $PingCount
    Write-Result "Gateway ping" $(if ($gatewayPing.Success) { "$($gatewayPing.AverageMs) ms avg, $($gatewayPing.LossPercent)% loss" } else { "Failed" }) $(if ($gatewayPing.Success) { "OK" } else { "Fail" })
}

$internetPing = Test-Ping -Target $PingHost -Count $PingCount
Write-Result "Internet ping" $(if ($internetPing.Success) { "$($internetPing.AverageMs) ms avg, $($internetPing.LossPercent)% loss to $PingHost" } else { "Failed to $PingHost" }) $(if ($internetPing.Success) { "OK" } else { "Fail" })

$dnsResolved = Resolve-DnsName $DnsName -Type A -ErrorAction SilentlyContinue | Select-Object -First 1
Write-Result "DNS lookup" $(if ($dnsResolved) { "$DnsName -> $($dnsResolved.IPAddress)" } else { "Failed for $DnsName" }) $(if ($dnsResolved) { "OK" } else { "Fail" })

Write-Section "Diagnosis"
if (-not $wifi -or $wifi["State"] -ne "connected") {
    Write-Result "Summary" "Wi-Fi is not connected." "Fail"
} elseif (-not $ipv4) {
    Write-Result "Summary" "Connected to Wi-Fi, but no IPv4 address was assigned." "Fail"
} elseif ($gateway -and -not $gatewayPing.Success) {
    Write-Result "Summary" "Connected locally, but the router/gateway is not responding." "Fail"
} elseif (-not $internetPing.Success -and $dnsResolved) {
    Write-Result "Summary" "DNS works, but internet ping failed. A firewall or upstream outage may be involved." "Warn"
} elseif ($internetPing.Success -and -not $dnsResolved) {
    Write-Result "Summary" "Internet is reachable, but DNS is failing." "Fail"
} elseif ($internetPing.Success -and $dnsResolved) {
    Write-Result "Summary" "Wi-Fi and internet look healthy." "OK"
} else {
    Write-Result "Summary" "Wi-Fi is connected, but connectivity looks limited." "Warn"
}