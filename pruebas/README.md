# Pruebas de rendimiento — TicketMania

Guía de ejecución local y de integración continua del plan de JMeter para la API de compra de boletas.

## Contenido

| Archivo | Descripción |
|---|---|
| `jmeter/Ticketmania.jmx` | Plan de pruebas: tarifas, selección de tarifa y pago |
| `jmeter/datos.csv` | Datos de entrada `tarifa,cantidad` |
| `evidencias/resumen.md` | Resumen de la última ejecución local |
| `../api/ticketmania_simple.py` | API bajo prueba |

## Requisitos

- Python 3.8 o superior.
- Java 17 (JMeter 5.6.3 requiere Java 8 o superior; el taller usa Java 17).
- Apache JMeter 5.6.3.
- Opcional para monitoreo local: Plugins Manager, `jpgc-Standard Set`, `jpgc-PerfMon Metrics Collector` y ServerAgent 2.2.1.

## 1. Ejecutar la API

Desde la raíz del repositorio:

```bash
python3 api/ticketmania_simple.py
```

La API queda en `http://127.0.0.1:8080`. Verifica:

```bash
curl http://127.0.0.1:8080/api/salud
curl http://127.0.0.1:8080/api/tarifas
```

Mantén la terminal abierta mientras JMeter ejecuta el plan. Si cierras la API, las peticiones fallarán con errores de conexión.

## 2. Escenario del plan

`Ticketmania.jmx` está configurado para el despliegue en CI:

| Parámetro | Valor |
|---|---|
| Hilos | 200 (`-Jthreads` para cambiarlo) |
| Periodo de subida | 300 s (`-Jramp` para cambiarlo) |
| Bucles | 1 |
| Temporizador | Aleatorio uniforme, 500 a 1500 ms |
| CSV | `datos.csv` (`-JcsvFile` para cambiarlo) |
| Puerto API | `8080` (`-Jport` para cambiarlo) |

El flujo de cada usuario es:

1. `GET /api/tarifas`
2. `POST /api/seleccion` con la tarifa y cantidad del CSV
3. `POST /api/pago` con la reserva extraída por el JSON Extractor

El plan incluye:

- Valores por Defecto para Petición HTTP con servidor `127.0.0.1` y puerto `8080`.
- Gestor de Cabecera HTTP con `Accept` y `Content-Type: application/json`.
- JSON Extractor `num_reserva` sobre `$.reserva`.
- JSON Assertion que exige `estado = APROBADO`.
- Response Assertions para códigos 200 y 201.
- Debug Sampler deshabilitado.

## 3. Ejecución local

Abre una terminal en `pruebas/jmeter/` (importante: `datos.csv` se resuelve desde la carpeta de ejecución):

```bash
cd pruebas/jmeter
```

### Prueba rápida con 10 usuarios

```bash
jmeter -n -t Ticketmania.jmx -Jthreads=10 -Jramp=1 \
  -l resultados.jtl -j jmeter.log \
  -e -o reporte-rendimiento
```

### Escenario completo del taller

```bash
jmeter -n -t Ticketmania.jmx \
  -l resultados.jtl -j jmeter.log \
  -e -o reporte-rendimiento
```

Abre `pruebas/jmeter/reporte-rendimiento/index.html` en el navegador.

Para ejecutar desde la interfaz gráfica:

```bash
jmeter -t Ticketmania.jmx
```

En la GUI cambia temporalmente los hilos a 10 para depurar. Antes de medir en serio, usa modo no-GUI: la interfaz consume recursos del mismo equipo.

## 4. Plugins y monitoreo local

Estos pasos son opcionales y se hacen en tu computador. No son necesarios para el pipeline de CI.

### Plugins Manager

1. Descarga `plugins-manager.jar` desde `https://jmeter-plugins.org/get/`.
2. Cópialo en `lib/ext` de la instalación de JMeter.
3. Reinicia JMeter y abre `Options > Plugins Manager`.
4. Instala:
   - `jpgc-Standard Set`: listeners en tiempo real y Ultimate Thread Group.
   - `jpgc-PerfMon Metrics Collector`: CPU, memoria y red.
5. Pulsa `Apply Changes and Restart JMeter`.

### Listeners locales

Agrégalos manualmente en la GUI para analizar la ejecución local:

- Sobre el Grupo de Hilos: `Añadir > Receptor > jp@gc - Transactions per Second`.
- Sobre el Grupo de Hilos: `Añadir > Receptor > jp@gc - PerfMon Metrics Collector`.
- Para estrés: `Añadir > Hilos (Usuarios) > jp@gc - Ultimate Thread Group`.
- Para concurrencia: `Añadir > Hilos (Usuarios) > jp@gc - Concurrency Thread Group`.

### ServerAgent

1. Descarga ServerAgent 2.2.1 desde `http://jmeterplugins.com/downloads/index.html`.
2. Descomprímelo y ejecuta `startAgent.bat` en Windows o `./startAgent.sh` en Linux/Mac.
3. Deja la ventana abierta; escucha en el puerto `4444`.
4. En PerfMon configura:
   - Host / IP: `localhost`
   - Port: `4444`
   - Metric to collect: `CPU` y `Memory`
   - Interval: `1000` ms

El ServerAgent debe estar activo antes de iniciar la prueba. Si falla por SIGAR en tu sistema, registra la limitación: no impide ejecutar el plan de JMeter.

## 5. Lectura de resultados

### Reporte resumen

| Columna | Qué mirar |
|---|---|
| `# Muestras` | Total de peticiones ejecutadas |
| `Media (ms)` | Promedio del tiempo de respuesta |
| `Desv. Estándar` | Dispersión de los tiempos |
| `% Error` | Porcentaje de respuestas fallidas |
| `Rendimiento` | Peticiones por segundo |

### Reporte HTML

- `p95`: tiempo de respuesta del 95 % de las peticiones. Es más útil que el promedio para detectar picos.
- `Throughput`: peticiones por segundo. Si se estanca mientras suben los usuarios, hay saturación.
- `Error %`: un `503` cuenta como error.

### Transactions per Second

Una línea que sube y se estabiliza indica carga sostenida. Si se aplana mientras aumentan los usuarios, el sistema está saturado.

### PerfMon

- CPU: un pico al inicio es normal; si se mantiene alto, el equipo puede ser el cuello de botella.
- Memory: si crece sin detenerse, puede haber una fuga.
- JMeter y la API comparten equipo, así que el resultado mide a ambos.

## 6. Criterios de aceptación

- `% Error` igual a `0,00 %`.
- Todas las respuestas de `/api/pago` con `estado = APROBADO`.
- Códigos esperados: `200` en tarifas, `201` en selección y `200` en pago.
- Los 200 usuarios completan el flujo sin errores de conexión.
- El reporte HTML se genera y queda disponible como artefacto.

## 7. Pipeline de GitHub Actions

El flujo `.github/workflows/ci.yml`:

1. Instala Python 3.11, Java 17 y JMeter 5.6.3.
2. Levanta la API en el puerto `8080` y espera `/api/salud`.
3. Ejecuta JMeter sin GUI desde `pruebas/jmeter/`.
4. Genera `resultados.jtl` y el reporte HTML `reporte-rendimiento`.
5. Sube el artefacto `reporte-rendimiento` con `if: always()`, incluso si la prueba falla.
6. Revisa el JTL y deja el job en rojo si hay muestras fallidas.

Se ejecuta con `push` a `main`/`master`, en pull requests y manualmente con `workflow_dispatch`.

## 8. Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `Non HTTP response code: java.net.ConnectException` | La API no está corriendo | Ejecuta `api/ticketmania_simple.py` y verifica `/api/salud` |
| `404` al pagar | La reserva ya se consumió | Genera una reserva nueva para cada pago |
| `num_reserva_not_found` | El JSON Extractor no encontró `reserva` | Revisa el cuerpo de la respuesta de selección y la ruta `$.reserva` |
| No encuentra `datos.csv` | JMeter se ejecutó desde otra carpeta | Ejecuta desde `pruebas/jmeter/` o usa `-JcsvFile=ruta/completa/datos.csv` |
| `reporte-rendimiento` ya existe | JMeter no sobrescribe la carpeta de salida | Borra la carpeta antes de ejecutar |
| El puerto 8080 está ocupado | Otro proceso usa el puerto | Usa `-Jport=9000` y arranca la API con `--puerto 9000` |
| El job queda en rojo | Alguna muestra falló o no se generó el JTL | Descarga el artefacto y revisa `resultados.jtl` y `jmeter.log` |

## 9. Experimentación local (taller individual)

El taller de carga, estrés y concurrencia vive en `pruebas/experimentacion/` y es independiente del despliegue: el pipeline **no** ejecuta estos planes.

- `experimentacion/planes/`: planes parametrizables por escenario.
- `experimentacion/ENTREGA.md`: las 10 preguntas, escenarios, resultados medidos e interpretación.
- `experimentacion/README.md`: cómo ejecutar y qué significa cada escenario.

Para correrlo, levanta la API en otro puerto y ejecuta el script desde esa carpeta:

```bash
python3 api/ticketmania_simple.py --puerto 9000
cd pruebas/experimentacion
./ejecutar-experimentos.ps1
```
