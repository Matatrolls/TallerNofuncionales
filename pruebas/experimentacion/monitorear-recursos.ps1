param(
    [string]$Salida = "recursos.csv",
    [int]$DuracionSeg = 90,
    [int]$IntervaloSeg = 1
)

"timestamp,cpu_percent,mem_available_mb,python_ws_mb,java_ws_mb" | Set-Content -Encoding UTF8 -Path $Salida
$inicio = Get-Date
$cultura = [System.Globalization.CultureInfo]::InvariantCulture

while (((Get-Date) - $inicio).TotalSeconds -lt $DuracionSeg) {
    try {
        $cpuObj = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction Stop
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $cpu = [double]$cpuObj.PercentProcessorTime
        $mem = [double]$os.FreePhysicalMemory / 1024
    } catch {
        Start-Sleep -Seconds 1
        continue
    }

    $py = (Get-Process python -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum).Sum
    $jv = (Get-Process java -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum).Sum
    if (-not $py) { $py = 0 }
    if (-not $jv) { $jv = 0 }

    $ts = (Get-Date).ToString("o")
    $linea = [string]::Format($cultura, "{0},{1:F1},{2:F0},{3:F0},{4:F0}",
        $ts, $cpu, $mem, ($py / 1MB), ($jv / 1MB))
    Add-Content -Encoding UTF8 -Path $Salida -Value $linea

    Start-Sleep -Seconds $IntervaloSeg
}
