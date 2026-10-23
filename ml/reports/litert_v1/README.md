# AgroVida LiteRT v1 — semana 10

El modelo YOLOv8 de la semana 8 se exportó a LiteRT/TFLite con entrada
`float32` de forma `1 × 3 × 224 × 224` (RGB, NCHW) y salida para tres clases,
en este orden: `cordana`, `saludable`, `sigatoka`.

## Comprobación de la conversión

La versión móvil conserva exactamente el resultado del modelo original en el
subconjunto de prueba:

- 230 de 238 imágenes correctas;
- exactitud de 96.64 %;
- F1 macro de 97.38 %;
- los mismos ocho errores que el archivo `.pt`.

Esto confirma que la conversión no redujo la precisión medida. Los archivos
`test_report.json` y `test_predictions.csv` contienen el detalle.

## Umbral seleccionado

El umbral se eligió únicamente con las 239 fotografías de validación, sin usar
prueba para tomar la decisión. Se seleccionó **0.95**:

- acepta 224 de 239 imágenes de validación (93.72 % de cobertura);
- obtiene 99.11 % de exactitud entre los resultados aceptados;
- reduce de cinco a dos los errores aceptados;
- las 15 imágenes restantes se consideran `no concluyentes`.

Un umbral alto no elimina todos los errores. La aplicación debe presentar el
resultado como orientación y recomendar una revisión profesional.

## Reproducir

```powershell
python ml/scripts/calibrate_threshold.py `
  --predictions ml/reports/litert_v1/val_predictions.csv `
  --output ml/reports/litert_v1/threshold_calibration.json `
  --selected 0.95
```

El modelo integrado en Flutter está en
`assets/models/agrovida_banano_v1.tflite`. Los pesos fuente dentro de
`ml/models` continúan excluidos del repositorio.
