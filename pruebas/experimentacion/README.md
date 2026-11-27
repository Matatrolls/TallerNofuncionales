# Experimentación local — JMeter · TicketMania

Taller individual de carga, estrés y concurrencia sobre la API de TicketMania. Es independiente del despliegue de `pruebas/jmeter/Ticketmania.jmx`: este directorio **no lo ejecuta el pipeline**, el despliegue sigue igual.

Las 10 preguntas del taller, sus escenarios, resultados medidos e interpretación están en [`ENTREGA.md`](ENTREGA.md).

## Estructura

| Archivo | Descripción |
|---|---|
| `planes/carga.jmx` | Flujo completo (tarifas → selección → pago), parametrizable. Q1, Q2, Q3, Q10 |
| `planes/estres.jmx` | Igual que `carga.jmx`, pensado para las corridas escalonadas. Q4 |
| `planes/duracion.jmx` | Flujo completo con *scheduler* y duración. Q5 |
| `planes/solo-tarifas.jmx` | Solo `GET /api/tarifas` (lectura). Q6 |
| `planes/solo-seleccion.jmx` | Solo `POST /api/seleccion`, con validación `total = precio × cantidad`. Q6, Q8, Q9 |
| `planes/concurrencia.jmx` | `POST /api/seleccion` con Temporizador sincronizado de 500. Q7, Q8 |
| `planes/recursos.jmx` | Flujo completo con PerfMon preconfigurado (deshabilitado por defecto). Q10 |
| `datos.csv` | Datos `tarifa,cantidad,precio_esperado` para validar el total |
| `ejecutar-experimentos.ps1` | Ejecuta los escenarios y genera JTL + reporte HTML por corrida |
| `monitorear-recursos.ps1` | Muestrea CPU, memoria y *working set* de Python/Java a CSV |
| `resumir-resultados.py` | Resume los JTL (medias, p95, throughput, errores) |
| `presentacion/Experimentacion_Ticketmania.pptx` | Presentación con las 10 preguntas, tablas y capturas de los reportes |
| `presentacion/generar-presentacion.py` | Regenera la presentación a partir de los datos |
| `resultados/` | Salidas de cada corrida (ignorado en Git) |

## Requisitos

- Python 3.8 o superior.
- Java 17 o superior y Apache JMeter 5.6.3.
- Opcional: `jpgc-PerfMon Metrics Collector` + ServerAgent. En este equipo el plugin está instalado, pero ServerAgent 2.2.3 falla por SIGAR con Java 21; por eso Q10 usa contadores nativos de Windows (`Get-CimInstance`).

## Cómo ejecutar

1. Desde la raíz del repositorio, levanta la API en el puerto `9000`:

   ```powershell
   python api/ticketmania_simple.py --puerto 9000
   ```

2. En otra terminal, entra a este directorio y ejecuta un escenario o todos:

   ```powershell
   cd pruebas/experimentacion
   .\ejecutar-experimentos.ps1 -Solo "q1_20,q1_500"
   .\ejecutar-experimentos.ps1
   ```

   Ajusta la ruta de JMeter si no está en la ruta por defecto:

   ```powershell
   .\ejecutar-experimentos.ps1 -Jmeter "C:\ruta\a\jmeter.bat" -Solo "q1_500"
   ```

3. Revisa `resultados/<escenario>-report/index.html` y resume los JTL:

   ```powershell
   python resumir-resultados.py
   ```

4. Para monitorear hardware durante una corrida:

   ```powershell
   .\monitorear-recursos.ps1 -Salida resultados\q10_recursos.csv -DuracionSeg 45
   ```

## Escenarios

| Escenario | Plan | Parámetros principales | Pregunta |
|---|---|---|---|
| `q1_20` / `q1_500` | `carga.jmx` | 20 / 500 hilos, ramp 300 s | Q1 |
| `q2_ramp1` / `q2_ramp60` | `carga.jmx` | 100 hilos, ramp 1 / 60 s | Q2 |
| `q3_con_timer` / `q3_sin_timer` | `carga.jmx` | 100 hilos, ramp 1 s, 5 bucles, temporizador sí/no | Q3 |
| `q4_50/100/250/500` | `estres.jmx` | 50/100/250/500 hilos, ramp 30 s | Q4 |
| `q5_60s` / `q5_600s` | `duracion.jmx` | 100 hilos, duración 60 / 600 s | Q5 |
| `q6_tarifas` / `q6_seleccion` (+ `_burst`) | planes de un endpoint | 200 hilos, ramp 30 s / ramp 1 s | Q6 |
| `q7_concurrencia` | `concurrencia.jmx` | 500 hilos, ramp 0, sincronizado | Q7 |
| `q8_sincronizado` / `q8_distribuido` | `concurrencia.jmx` / `solo-seleccion.jmx` | 500 hilos, ramp 0 / ramp 30 | Q8 |
| `q9_total` | `solo-seleccion.jmx` | 500 hilos, ramp 30, aserción de total | Q9 |
| `q10_recursos` | `carga.jmx` + monitor nativo | 500 hilos, ramp 20 | Q10 |

## Notas

- La API y JMeter comparten computador: los tiempos incluyen la contención de ambos.
- La API es `ThreadingHTTPServer` sin límite de capacidad; el `listen backlog` por defecto es pequeño. Con 500 conexiones realmente simultáneas aparecen fallos de conexión, no de lógica de negocio.
- Los JTL, logs, reportes y CSV de recursos se generan en `resultados/` y no se versionan.
