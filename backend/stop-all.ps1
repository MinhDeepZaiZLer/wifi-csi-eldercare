$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$PidFile = Join-Path $Root "logs\pids.txt"
if (-not (Test-Path $PidFile)) {
    Write-Host "Khong tim thay file pids.txt." -ForegroundColor Yellow
    exit 0
}
Get-Content $PidFile | ForEach-Object {
    if ($_ -match "^(.+)=(\d+)$") {
        $name = $Matches[1]
        $pidVal = [int]$Matches[2]
        if (Get-Process -Id $pidVal -ErrorAction SilentlyContinue) {
            Stop-Process -Id $pidVal -Force
            Write-Host "Da dung $name (PID $pidVal)" -ForegroundColor Green
        }
    }
}
Remove-Item $PidFile -Force
