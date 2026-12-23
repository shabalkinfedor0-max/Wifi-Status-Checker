# Wi-Fi Status Checker

A PowerShell script for Windows that checks your Wi-Fi connection and tells you what is wrong, if anything. It shows the connection details, the adapter and network settings, runs connectivity tests, and ends with a one-line diagnosis.

## Requirements

- Windows 10 or 11
- PowerShell 5.1 or newer
- A Wi-Fi adapter

## Usage

```powershell
.\Wifi-Checker.ps1
```

If scripts are blocked, allow them for the current session:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\Wifi-Checker.ps1
```

### Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `-PingHost` | `8.8.8.8` | Internet host to ping |
| `-DnsName` | `www.google.com` | Domain name used for the DNS lookup test |
| `-PingCount` | `4` | Number of pings sent to each target |

```powershell
.\Wifi-Checker.ps1 -PingHost 1.1.1.1 -DnsName example.com -PingCount 10
```

## What it checks

1. **Connection** (via `netsh wlan show interfaces`): state, SSID, signal strength (warns below 60%), radio type, channel, and receive and transmit rates.
2. **Adapter**: adapter name, description, link speed, IPv4 address, default gateway, and DNS servers.
3. **Connectivity**: ping to the gateway, ping to the internet host (average latency and packet loss), and a DNS lookup.
4. **Diagnosis**: a summary of the most likely problem.

Output is color coded: green is OK, yellow is a warning, red is a failure.

## Possible diagnoses

| Result | Meaning |
|--------|---------|
| Wi-Fi is not connected | No active wireless connection |
| No IPv4 address was assigned | Connected, but DHCP did not give an address |
| Gateway is not responding | Connected locally, but the router is not answering |
| DNS works, but internet ping failed | A firewall or upstream outage may be involved |
| Internet is reachable, but DNS is failing | Check your DNS server settings |
| Wi-Fi and internet look healthy | Everything passed |
| Connectivity looks limited | Connected, but something is off |

## Notes

- The script is read-only and does not change any settings.
- Errors are suppressed (`SilentlyContinue`), so missing data shows as "Not found" instead of an error.
