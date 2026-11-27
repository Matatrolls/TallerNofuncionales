param(
    [string]$Jmeter = "C:\Apache-Jmeter\apache-jmeter-5.6.3\bin\jmeter.bat",
    [int]$Port = 9000,
    [string]$Solo = ""
)

$ErrorActionPreference = "Stop"
$base = Split-Path -Parent $MyInvocation.MyCommand.Path
$planes = Join-Path $base "planes"
$resultados = Join-Path $base "resultados"
New-Item -ItemType Directory -Force -Path $resultados | Out-Null

$escenarios = @(
    @{ Nombre = "q1_20";            Plan = "carga.jmx";         Props = @{ threads = 20;  ramp = 300 } },
    @{ Nombre = "q1_500";           Plan = "carga.jmx";         Props = @{ threads = 500; ramp = 300 } },
    @{ Nombre = "q2_ramp1";         Plan = "carga.jmx";         Props = @{ threads = 100; ramp = 1 } },
    @{ Nombre = "q2_ramp60";        Plan = "carga.jmx";         Props = @{ threads = 100; ramp = 60 } },
    @{ Nombre = "q3_con_timer";     Plan = "carga.jmx";         Props = @{ threads = 100; ramp = 1; loops = 5 } },
    @{ Nombre = "q3_sin_timer";     Plan = "carga.jmx";         Props = @{ threads = 100; ramp = 1; loops = 5; timerDelay = 0; timerRange = 0 } },
    @{ Nombre = "q4_50";            Plan = "estres.jmx";        Props = @{ threads = 50;  ramp = 30 } },
    @{ Nombre = "q4_100";           Plan = "estres.jmx";        Props = @{ threads = 100; ramp = 30 } },
    @{ Nombre = "q4_250";           Plan = "estres.jmx";        Props = @{ threads = 250; ramp = 30 } },
    @{ Nombre = "q4_500";           Plan = "estres.jmx";        Props = @{ threads = 500; ramp = 30 } },
    @{ Nombre = "q5_60s";           Plan = "duracion.jmx";      Props = @{ threads = 100; ramp = 10; duration = 60 } },
    @{ Nombre = "q5_600s";          Plan = "duracion.jmx";      Props = @{ threads = 100; ramp = 10; duration = 600 } },
    @{ Nombre = "q6_tarifas";       Plan = "solo-tarifas.jmx";  Props = @{ threads = 200; ramp = 30 } },
    @{ Nombre = "q6_seleccion";     Plan = "solo-seleccion.jmx";Props = @{ threads = 200; ramp = 30 } },
    @{ Nombre = "q6_tarifas_burst"; Plan = "solo-tarifas.jmx";  Props = @{ threads = 200; ramp = 1 } },
    @{ Nombre = "q6_seleccion_burst"; Plan = "solo-seleccion.jmx"; Props = @{ threads = 200; ramp = 1 } },
    @{ Nombre = "q7_concurrencia";  Plan = "concurrencia.jmx";  Props = @{ threads = 500; ramp = 0; timerDelay = 0; timerRange = 0 } },
    @{ Nombre = "q8_sincronizado";  Plan = "concurrencia.jmx";  Props = @{ threads = 500; ramp = 0; timerDelay = 0; timerRange = 0 } },
    @{ Nombre = "q8_distribuido";   Plan = "solo-seleccion.jmx";Props = @{ threads = 500; ramp = 30 } },
    @{ Nombre = "q9_total";         Plan = "solo-seleccion.jmx";Props = @{ threads = 500; ramp = 30 } },
    @{ Nombre = "q10_recursos";     Plan = "carga.jmx";         Props = @{ threads = 500; ramp = 20 } }
)

function Ejecutar-Escenario {
    param($Escenario)

    $nombre = $Escenario.Nombre
    $jtl = Join-Path $resultados "$nombre.jtl"
    $log = Join-Path $resultados "$nombre.log"
    $reporte = Join-Path $resultados "$nombre-report"

    if (Test-Path $reporte) { Remove-Item -Recurse -Force $reporte }
    if (Test-Path $jtl) { Remove-Item -Force $jtl }

    $args = @(
        "-n",
        "-t", (Join-Path $planes $Escenario.Plan),
        "-Jport=$Port",
        "-JcsvFile=datos.csv",
        "-l", $jtl,
        "-j", $log,
        "-e", "-o", $reporte
    )
    foreach ($clave in $Escenario.Props.Keys) {
        $args += "-J$clave=$($Escenario.Props[$clave])"
    }

    Write-Host "=== Ejecutando $nombre ($($Escenario.Plan)) ==="
    & $Jmeter @args | Select-Object -Last 4
}

$seleccionados = if ([string]::IsNullOrWhiteSpace($Solo)) {
    $escenarios
} else {
    $nombres = $Solo.Split(",") | ForEach-Object { $_.Trim() }
    $escenarios | Where-Object { $nombres -contains $_.Nombre }
}

foreach ($e in $seleccionados) {
    Ejecutar-Escenario $e
}
