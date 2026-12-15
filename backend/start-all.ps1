# Khoi dong toan bo 8 microservices voi gioi han RAM de tranh OOM tren Windows
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$LogsDir = Join-Path $Root "logs"
New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null

# Nap bien moi truong tu .env neu ton tai
$EnvFile = Join-Path $Root ".env"
if (Test-Path $EnvFile) {
    Get-Content $EnvFile | ForEach-Object {
        $line = $_.Trim()
        if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
            $parts = $line.Split("=", 2)
            [Environment]::SetEnvironmentVariable($parts[0].Trim(), $parts[1].Trim(), "Process")
        }
    }
}

$Services = @(
    @{ Name = "discovery_server";     Wait = 8 },
    @{ Name = "identity_service";     Wait = 4 },
    @{ Name = "care_service";         Wait = 4 },
    @{ Name = "device_service";       Wait = 4 },
    @{ Name = "monitoring_service";   Wait = 4 },
    @{ Name = "event_service";        Wait = 4 },
    @{ Name = "notification_service"; Wait = 4 },
    @{ Name = "api_gateway";          Wait = 4 }
)

$PidFile = Join-Path $LogsDir "pids.txt"
if (Test-Path $PidFile) { Remove-Item $PidFile -Force }

foreach ($svc in $Services) {
    $name = $svc.Name
    $jar = Join-Path $Root "$name\target\$name-0.0.1-SNAPSHOT.jar"
    if (-not (Test-Path $jar)) {
        Write-Host "Khong tim thay JAR: $jar. Hay chay '.\mvnw.cmd package -DskipTests' trong $name." -ForegroundColor Red
        continue
    }
    $outLog = Join-Path $LogsDir "$name.out.log"
    $errLog = Join-Path $LogsDir "$name.err.log"
    Write-Host "Dang khoi dong $name ..." -ForegroundColor Cyan
    $proc = Start-Process -FilePath "java" `
        -ArgumentList "-Xms32m", "-Xmx192m", "-XX:+UseSerialGC", "-jar", $jar `
        -RedirectStandardOutput $outLog `
        -RedirectStandardError $errLog `
        -WindowStyle Hidden `
        -PassThru
    Add-Content -Path $PidFile -Value "$name=$($proc.Id)"
    Start-Sleep -Seconds $svc.Wait
}

Write-Host "Da khoi dong xong! Xem log tai $LogsDir" -ForegroundColor Green
