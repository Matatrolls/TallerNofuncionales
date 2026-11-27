# Resumen de ejecución local

Fecha: 2026-11-27
Sistema: Windows
API: `api/ticketmania_simple.py`
Plan: `pruebas/jmeter/Ticketmania.jmx`
Datos: `pruebas/jmeter/datos.csv`

## Entorno

- Python 3.15.2
- Java 21.0.12.1 LTS
- Apache JMeter 5.6.3
- Puerto local de la API: `9000` (el puerto `8080` estaba ocupado por otro proceso Java en el equipo; el plan conserva `8080` como valor por defecto y el CI lo usa en `8080`)

## Comando ejecutado

```bash
cd pruebas/jmeter
jmeter -n -t Ticketmania.jmx -Jport=9000 \
  -l resultados-full.jtl -j jmeter-full.log \
  -e -o reporte-full
```

## Resultado global

| Métrica | Valor |
|---|---|
| Usuarios | 200 |
| Periodo de subida | 300 s |
| Bucles por usuario | 1 |
| Muestras totales | 600 |
| Muestras fallidas | 0 |
| Error % | 0,00 % |
| Duración | 299,67 s |
| Throughput | 2,00 peticiones/s |
| Media | 6,17 ms |
| p95 | 9 ms |
| Mínimo | 3 ms |
| Máximo | 83 ms |

## Detalle por sampler

| Sampler | Muestras | Media (ms) | p95 (ms) | Máx (ms) | Fallos | Códigos |
|---|---:|---:|---:|---:|---:|---|
| Tarifas | 200 | 6,25 | 9 | 83 | 0 | 200 |
| SeleccionTarifaYCantidad | 200 | 6,08 | 8 | 40 | 0 | 201 |
| Pago | 200 | 6,16 | 11 | 24 | 0 | 200 |

## Prueba rápida previa

También se ejecutó un smoke test con 10 usuarios y ramp-up de 1 s:

- 30 muestras.
- 0 errores.
- Media: 8 ms.
- Máximo: 79 ms.

## Interpretación

- Los 200 usuarios completaron el flujo de tarifas, selección y pago sin errores.
- Todas las respuestas de pago cumplieron la aserción `estado = APROBADO`.
- Los códigos de respuesta fueron los esperados: `200`, `201` y `200`.
- El throughput se mantuvo estable en torno a 2 peticiones/s durante la subida de 5 minutos.
- El reporte HTML y el JTL se generaron correctamente. El JTL y el reporte quedan fuera de Git por tamaño; el artefacto del pipeline se llama `reporte-rendimiento`.
