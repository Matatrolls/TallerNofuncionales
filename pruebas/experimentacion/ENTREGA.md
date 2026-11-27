# Entrega — Experimentación JMeter local

**Taller:** carga, estrés y concurrencia sobre la API de TicketMania.
**Fecha de las corridas:** 2026-11-27.
**API:** `api/ticketmania_simple.py` en `http://127.0.0.1:9000` (el puerto 8080 estaba ocupado).
**JMeter:** 5.6.3, Java 21.0.12.1, Python 3.15.2, Windows.
**Plan de experimentación:** `pruebas/experimentacion/planes/` (no toca `pruebas/jmeter/Ticketmania.jmx` ni el pipeline).

El flujo completo de cada usuario hace `GET /api/tarifas`, `POST /api/seleccion` y `POST /api/pago`. Salvo que se indique otra cosa, el temporizador es aleatorio uniforme de 500 a 1500 ms y cada usuario ejecuta un bucle. Los datos de entrada están en `datos.csv` con `tarifa,cantidad,precio_esperado`.

> Todas las cifras salen de los JTL de `resultados/`. Los reportes HTML de cada corrida están en `resultados/<escenario>-report/index.html`. La API y JMeter comparten el mismo computador, así que los tiempos incluyen la contención de ambos.

---

## 04 · Carga

### Pregunta 1 — ¿Qué pasaría si subo de 20 a 500 usuarios? ¿Cambia el throughput, el tiempo de respuesta o ambos?

**Escenario:** `carga.jmx` con 20 y 500 hilos, ramp-up de 300 s en ambos casos, 1 bucle, temporizador activo. Cambia solo el número de usuarios.

| Usuarios | Muestras | Error % | Media | p95 | Máx | Rendimiento | Duración |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 20 | 60 | 0,00 % | 7,4 ms | 9 ms | 78 ms | 0,21 req/s | 287,0 s |
| 500 | 1.500 | 0,00 % | 5,8 ms | 9 ms | 95 ms | 4,98 req/s | 301,0 s |

Detalle por petición:

| Usuarios | Tarifas (media / p95) | Selección (media / p95) | Pago (media / p95) |
|---:|---:|---:|---:|
| 20 | 9,5 / 12,5 ms | 6,3 / 10,2 ms | 6,5 / 8,1 ms |
| 500 | 5,7 / 8 ms | 5,8 / 8 ms | 5,9 / 9 ms |

**Respuesta.** Al pasar de 20 a 500 usuarios el **throughput sube unas 23,7 veces** (0,21 → 4,98 req/s), porque con un ramp-up fijo de 300 s la tasa de llegada la define `usuarios / ramp`. El **tiempo de respuesta no empeora**: la media baja de 7,4 a 5,8 ms y el p95 se mantiene en 9 ms, con 0 % de error. En este rango la API no se satura; lo que cambia es cuántas peticiones completa por segundo. Si el equipo se saturara, veríamos el throughput aplanarse y la media/p95 subir.

**Evidencia:** `resultados/q1_20-report/`, `resultados/q1_500-report/`, `resultados/q1_20.jtl`, `resultados/q1_500.jtl`.

---

### Pregunta 2 — ¿Qué pasaría si el ramp-up pasa de 1 segundo a 60 segundos? ¿Cambia el pico inicial del reporte?

**Escenario:** `carga.jmx` con 100 hilos y ramp-up de 1 s frente a 60 s. Mismo temporizador y 1 bucle.

| Ramp-up | Muestras | Error % | Media | p95 | Máx | Rendimiento | Duración |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 s | 300 | 0,00 % | 87,3 ms | 321,1 ms | 355 ms | 41,85 req/s | 7,2 s |
| 60 s | 300 | 0,00 % | 10,8 ms | 23,1 ms | 166 ms | 4,94 req/s | 60,7 s |

El pico inicial se nota sobre todo en la primera petición:

| Ramp-up | Tarifas: media | Tarifas: p95 | Tarifas: rendimiento |
|---:|---:|---:|---:|
| 1 s | 218,9 ms | 342,1 ms | 128,70 req/s |
| 60 s | 13,2 ms | 25,2 ms | 1,72 req/s |

**Respuesta.** **Sí cambia el pico inicial.** Con ramp-up de 1 s los 100 usuarios arrancan casi al mismo tiempo: el reporte muestra un pico agudo de hilos activos, de peticiones por segundo y de tiempo de respuesta al comienzo; la media global sube a 87,3 ms y el p95 a 321 ms. Con 60 s la subida es gradual, el pico es mucho más bajo y ancho, y la media global queda en 10,8 ms. La misma carga total (300 muestras) se distribuye distinto en el tiempo.

**Evidencia:** `resultados/q2_ramp1-report/`, `resultados/q2_ramp60-report/`. En el reporte HTML revisar “Active Threads over Time” y “Hits per Second”.

---

### Pregunta 3 — ¿Qué pasaría si quito los temporizadores? ¿Cuánto sube el throughput y qué significa eso para la prueba?

**Escenario:** `carga.jmx` con 100 hilos, ramp-up de 1 s y 5 bucles, con temporizador de 500–1500 ms frente a temporizador en 0.

| Temporizador | Muestras | Error % | Media | p95 | Máx | Rendimiento | Duración |
|---|---:|---:|---:|---:|---:|---:|---:|
| Sí (500–1500 ms) | 1.500 | 0,00 % | 4,8 ms | 7 ms | 99 ms | 84,77 req/s | 17,7 s |
| No | 1.500 | 0,00 % | 154,1 ms | 265 ms | 465 ms | 343,33 req/s | 4,4 s |

**Respuesta.** Al quitar los temporizadores el **throughput sube unas 4 veces** (84,77 → 343,33 req/s) y la prueba dura menos de la cuarta parte (17,7 → 4,4 s). Lo que ocurre es que cada usuario dispara sus tres peticiones seguidas, sin el tiempo de “pensamiento” que tendría una persona real. Eso **mide la capacidad bruta de la API, no el comportamiento de un usuario**; además genera ráfagas que elevan la media y el p95 (4,8 → 154,1 ms y 7 → 265 ms) por contención instantánea. Para una prueba realista conviene conservar el temporizador; para buscar el techo de la API, quitarlo es válido siempre que se explique.

**Evidencia:** `resultados/q3_con_timer-report/`, `resultados/q3_sin_timer-report/`.

---

## 05 · Estrés

### Pregunta 4 — ¿Qué pasaría si escalono de 50 a 100, 250 y 500 usuarios? ¿En qué punto deja de crecer el throughput?

**Escenario:** `estres.jmx` (mismo flujo completo) en cuatro corridas con ramp-up de 30 s, 1 bucle y temporizador activo.

| Usuarios | Muestras | Error % | Media | p95 | Máx | Rendimiento |
|---:|---:|---:|---:|---:|---:|---:|
| 50 | 150 | 0,00 % | 35,1 ms | 226,2 ms | 589 ms | 4,83 req/s |
| 100 | 300 | 0,00 % | 6,1 ms | 9 ms | 66 ms | 9,34 req/s |
| 250 | 750 | 0,00 % | 5,8 ms | 9 ms | 52 ms | 23,38 req/s |
| 500 | 1.500 | 0,00 % | 5,0 ms | 7 ms | 68 ms | 46,57 req/s |

**Respuesta.** En este entorno el throughput **crece de forma casi lineal** con los usuarios: ~9,3 req/s por cada 100 usuarios (4,83 → 9,34 → 23,38 → 46,57), y **no aparece un punto de rodilla hasta 500 usuarios**. Tampoco suben la media ni el p95; el 0 % de error se mantiene. Es decir, con esta API simple y este computador, 500 usuarios todavía no saturan el sistema. La corrida de 50 usuarios muestra una media y un máximo más altos (35,1 ms y 589 ms) por el calentamiento inicial de la JVM/conexiones, no por carga; por eso conviene descartar el primer pico al comparar. Si se siguiera subiendo (o si la API tuviera cálculos más costosos), el throughput se aplanaría y los tiempos subirían: ese sería el punto de saturación.

**Evidencia:** `resultados/q4_50-report/`, `q4_100-report/`, `q4_250-report/`, `q4_500-report/`.

---

### Pregunta 5 — ¿Qué pasaría si la prueba dura 10 minutos en lugar de 1? ¿El tiempo de respuesta se mantiene o sube con el tiempo?

**Escenario:** `duracion.jmx` con 100 hilos, ramp-up de 10 s y duración de 60 s frente a 600 s, sin límite de bucles (el *scheduler* detiene la prueba).

| Duración | Muestras | Error % | Media | p95 | Máx | Rendimiento |
|---:|---:|---:|---:|---:|---:|---:|
| 60 s | 5.409 | 0,00 % | 5,2 ms | 7 ms | 132 ms | 91,92 req/s |
| 600 s | 59.108 | 0,00 % | 4,9 ms | 8 ms | 174 ms | 98,64 req/s |

**Respuesta.** **El tiempo de respuesta se mantiene**, incluso mejora levemente: media de 5,2 → 4,9 ms y p95 de 7 → 8 ms en 10 minutos, con 0 % de error y 59.108 muestras. No hay degradación progresiva ni acumulación: cada selección se paga y se elimina de memoria, así que la API no crece. El throughput sube un poco (91,92 → 98,64 req/s) porque el calentamiento inicial pesa menos en una prueba más larga. Si la media o el p95 hubieran subido con el tiempo, habría que sospechar de una fuga de memoria o de saturación sostenida; aquí no ocurre.

**Evidencia:** `resultados/q5_60s-report/`, `resultados/q5_600s-report/`. En el reporte de 600 s revisar la gráfica de tiempos a lo largo del tiempo.

---

### Pregunta 6 — ¿Qué pasaría si mido /api/tarifas (solo lectura) y /api/seleccion (crea reservas) con la misma carga? ¿Cuál cuesta más?

**Escenario:** `solo-tarifas.jmx` frente a `solo-seleccion.jmx`, 200 hilos. Se hicieron dos comparaciones: carga distribuida (ramp 30 s) y ráfaga (ramp 1 s). “Costo” = columna Media del reporte, en milisegundos.

Carga distribuida (ramp 30 s):

| Endpoint | Muestras | Error % | Media | p95 | Máx | Rendimiento |
|---|---:|---:|---:|---:|---:|---:|
| `GET /api/tarifas` | 200 | 0,00 % | 8,2 ms | 11 ms | 118 ms | 6,63 req/s |
| `POST /api/seleccion` | 200 | 0,00 % | 8,6 ms | 12 ms | 92 ms | 6,63 req/s |

Ráfaga (ramp 1 s):

| Endpoint | Muestras | Error % | Media | p95 | Máx | Rendimiento |
|---|---:|---:|---:|---:|---:|---:|
| `GET /api/tarifas` | 200 | 0,00 % | 20,0 ms | 132,1 ms | 178 ms | 126,18 req/s |
| `POST /api/seleccion` | 200 | 0,00 % | 323,5 ms | 394,0 ms | 409 ms | 132,28 req/s |

**Respuesta.** Con carga distribuida el costo es prácticamente igual (8,2 vs 8,6 ms) porque la tasa de llegada la impone el ramp-up. Cuando la carga llega en ráfaga, **`/api/seleccion` cuesta mucho más**: media 323,5 ms frente a 20,0 ms de tarifas (unas 16 veces), y p95 394 ms frente a 132 ms. La razón es que selección toma el `lock`, genera un UUID, escribe en el diccionario y devuelve más JSON, mientras que tarifas solo arma una lista de lectura. Además, selección deja reservas en memoria si no se pagan (aquí no se paga), lo que importa para recursos.

**Evidencia:** `resultados/q6_tarifas-report/`, `q6_seleccion-report/`, `q6_tarifas_burst-report/`, `q6_seleccion_burst-report/`.

---

## 06 · Concurrencia

### Pregunta 7 — ¿Qué pasaría si 500 usuarios crean reservas al mismo tiempo? ¿Todas las respuestas son exitosas?

**Escenario:** `concurrencia.jmx` con 500 hilos, ramp-up 0 y Temporizador sincronizado de 500 sobre `POST /api/seleccion`.

| Muestras | Códigos | Fallos | Error % | Media | p95 | Máx | Rendimiento |
|---:|---|---:|---:|---:|---:|---:|---:|
| 500 | 223 × `201`, 277 × error de conexión | 277 | 55,40 % | 469,7 ms | 1.028,2 ms | 1.121 ms | 437,83 req/s |

Detalle de los fallos: `Non HTTP response code: org.apache.http.conn.HttpHostConnectException` — `Connect to 127.0.0.1:9000 [...] failed` (277 casos). Las 223 peticiones que sí llegaron respondieron `201 Created`.

**Respuesta.** **No, no todas fueron exitosas.** Las 500 reservas disparadas a la vez provocaron 277 fallos (55,4 %) y solo 223 respuestas `201`. Los fallos son **de conexión TCP, no de lógica de negocio**: la API usa `ThreadingHTTPServer` con un *listen backlog* pequeño; al llegar 500 conexiones en el mismo instante, el sistema operativo rechaza parte de ellas antes de que el servidor las acepte. Las reservas que sí entraron se crearon correctamente y pasaron la aserción de total (todas `201`). Para que las 500 fueran exitosas habría que aumentar el backlog del servidor, limitar la concurrencia o distribuir la llegada; ese es justamente el hallazgo de la prueba de concurrencia.

**Evidencia:** `resultados/q7_concurrencia.jtl` (columna `responseCode`), `resultados/q7_concurrencia-report/`.

---

### Pregunta 8 — ¿Qué pasaría si los usuarios disparan a la vez con el Temporizador sincronizado, frente a cuando llegan distribuidos?

**Escenario:** `concurrencia.jmx` (500 hilos, ramp 0, Temporizador sincronizado) frente a `solo-seleccion.jmx` (500 hilos, ramp 30 s), ambos sobre `POST /api/seleccion`.

| Variante | Muestras | Error % | Media | p95 | Máx | Rendimiento |
|---|---:|---:|---:|---:|---:|---:|
| Sincronizado | 500 | 51,20 % | 393,0 ms | 1.166,0 ms | 1.202 ms | 399,04 req/s |
| Distribuido | 500 | 0,00 % | 7,3 ms | 10 ms | 89 ms | 16,66 req/s |

**Respuesta.** El Temporizador sincronizado produce una **ráfaga**: todos los hilos esperan a completar el grupo de 500 y disparan a la vez. Eso eleva la media a 393 ms, el p95 a 1.166 ms y provoca 51,2 % de fallos de conexión; el rendimiento instantáneo es altísimo (399 req/s) pero insostenible. Distribuidos en 30 s, los mismos 500 usuarios terminan sin errores, con media de 7,3 ms y p95 de 10 ms. La diferencia no está en la capacidad de la lógica (que es la misma) sino en **cómo llega la carga**: la ráfaga satura la cola de conexiones y empeora la cola de latencia; la llegada distribuida suaviza el sistema.

**Evidencia:** `resultados/q8_sincronizado-report/`, `resultados/q8_distribuido-report/`.

---

### Pregunta 9 — ¿Qué pasaría si el total cobrado no coincide con precio × cantidad bajo carga? ¿Cómo lo validarías con el CSV?

**Escenario:** `solo-seleccion.jmx` con 500 hilos y ramp 30 s. El CSV `datos.csv` incluye `tarifa,cantidad,precio_esperado`. El plan extrae `total` de la respuesta y lo compara con `precio_esperado × cantidad`; `carga.jmx` hace lo mismo con el `total` que devuelve el pago.

| Muestras | Error HTTP | Fallos de aserción de total | Error % | Media | p95 | Máx |
|---:|---:|---:|---:|---:|---:|---:|
| 500 | 0 | 0 | 0,00 % | 8,8 ms | 15 ms | 189 ms |

**Respuesta.** Lo validaría **en el propio JMeter, con el CSV como fuente de verdad**: una columna `precio_esperado` por fila, un *JSON Extractor* que lea `total` de la respuesta y una aserción (JSR223/Groovy) que exija `total == precio_esperado × cantidad`. Así, cada muestra comprueba el cálculo con los datos de entrada que le tocaron. En esta corrida las 500 selecciones dieron `201` y **0 fallos de aserción**: el total coincidió siempre con `precio × cantidad`. Si bajo carga apareciera una discrepancia, la aserción marcaría esa muestra como fallida y el JTL permitiría identificar la fila y el valor esperado. En `carga.jmx` se valida también el `total` devuelto por el pago, con el mismo criterio.

**Evidencia:** `resultados/q9_total.jtl` (columna `failureMessage` vacía), `resultados/q9_total-report/`; aserción en `planes/solo-seleccion.jmx` y `planes/carga.jmx`.

---

## 07 · Recursos

### Pregunta 10 — ¿Qué pasaría si subo a 500 usuarios? ¿Cómo se comportan la memoria y la CPU durante la prueba? ¿Llegan a saturarse? ¿Cuánto cambia el tiempo de respuesta cuando eso pasa?

**Escenario:** `carga.jmx` con 500 hilos y ramp 20 s, mientras `monitorear-recursos.ps1` muestrea CPU, memoria disponible y *working set* de Python (API) y Java (JMeter) cada segundo.

Resultados de la prueba:

| Muestras | Error % | Media | p95 | Máx | Rendimiento | Duración |
|---:|---:|---:|---:|---:|---:|---:|
| 1.500 | 0,00 % | 7,3 ms | 16 ms | 115 ms | 66,62 req/s | 22,5 s |

Recursos durante la corrida:

| Métrica | Mínimo | Media | Máximo |
|---|---:|---:|---:|
| CPU del equipo | 6 % | 43,4 % | 78 % |
| Memoria disponible | 6.454 MB | 6.579 MB | 6.824 MB |
| Working set de Python (API) | 39 MB | 39 MB | 39 MB |
| Working set de Java (JMeter) | 145 MB | 336 MB | 467 MB |

**Respuesta.** Con 500 usuarios la CPU llegó a un **pico de 78 %** pero no se saturó (no se mantuvo cerca del 100 %), y la memoria disponible bajó alrededor de 200–370 MB durante la prueba, recuperándose al terminar. La API mantuvo un *working set* **constante de 39 MB** (las reservas se pagan y se eliminan), mientras que el consumo que más creció fue el de **JMeter (145 → 467 MB)**, no el de la API. El tiempo de respuesta se mantuvo estable (media 7,3 ms, p95 16 ms) y no hubo errores, así que **no se observó el punto en que la saturación degrade la respuesta**. Si se subiera más la carga, el indicador sería CPU sostenida cerca del 100 % y subida de la media/p95; aquí no se alcanzó.

**Limitación de medición:** se instalaron `jpgc-PerfMon` y ServerAgent 2.2.3, pero ServerAgent se cae al iniciar por un fallo nativo de SIGAR (`sigar-amd64-winnt.dll`) con Java 21. Por eso la CPU y la memoria se midieron con contadores nativos de Windows (`Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor` y `Win32_OperatingSystem`), que miden el equipo completo e incluyen a JMeter y a la API. `planes/recursos.jmx` queda con el listener de PerfMon preconfigurado y deshabilitado para cuando se disponga de un Java compatible con SIGAR.

**Evidencia:** `resultados/q10_recursos-report/`, `resultados/q10_recursos.csv`.

---

## Limitaciones generales

- **API y JMeter comparten computador:** los tiempos y el consumo de CPU incluyen a ambos; no es una medición aislada de la API.
- **API de juguete:** `ticketmania_simple.py` no tiene topes, cola, límite de boletas ni token. Por eso el throughput crece casi lineal y no aparece saturación de negocio; lo que sí aparece es el límite de conexiones del servidor HTTP.
- **Fallos de conexión en ráfaga:** los errores de Q7 y Q8 son `HttpHostConnectException`, no errores de la lógica. Se explican por el *listen backlog* del `ThreadingHTTPServer`.
- **PerfMon no utilizable:** ServerAgent 2.2.3 falla por SIGAR con Java 21. Se usó monitoreo nativo de Windows como equivalente.
- **Los resultados son de un equipo y una fecha:** no deben generalizarse como capacidad de producción; sirven para comparar los escenarios entre sí.

## Cómo reproducir

```powershell
# 1) API
python api/ticketmania_simple.py --puerto 9000

# 2) Experimentos (desde pruebas/experimentacion)
.\ejecutar-experimentos.ps1

# 3) Resumen de los JTL
python resumir-resultados.py
```

Cada corrida deja `resultados/<escenario>.jtl`, `resultados/<escenario>.log` y `resultados/<escenario>-report/index.html`. Todo eso está ignorado en Git.
