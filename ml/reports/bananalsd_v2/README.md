# AgroVida diagnóstico de banano v2

La versión v2 amplía el diagnóstico local con **Pestalotiopsis** y conserva
Cordana, Sigatoka y hoja saludable. El modelo ejecutado por la aplicación es
`assets/models/agrovida_banano_v2.tflite`.

## Fuente y preparación

- Dataset: Banana Leaf Spot Diseases (BananaLSD), versión 1.
- DOI: `10.17632/9tb7k297ff.1`.
- Licencia: CC BY 4.0.
- Fuente usada: solo `OriginalSet`, 937 fotografías de campo etiquetadas por
  un fitopatólogo.
- Se retiraron 39 archivos duplicados exactos.
- División reproducible: 628 entrenamiento, 135 validación y 135 prueba.
- Las imágenes duplicadas o visualmente similares se mantienen en el mismo
  subconjunto para reducir fuga de información.

El detalle de cada fotografía, su etiqueta, división y SHA-256 está en
`ml/data/bananalsd_v2/manifest.csv`. La huella SHA-256 del archivo fuente está
en `ml/data/bananalsd_v2/dataset_summary.json`.

## Entrenamiento

- Arquitectura: YOLOv8n de clasificación con pesos iniciales de ImageNet.
- Resolución: 224 × 224 RGB.
- Épocas: 50.
- Semilla: 42.
- GPU: NVIDIA GeForce RTX 5060 Laptop GPU.
- Umbral seleccionado con validación: 0.95.

## Resultado reservado de prueba

| Métrica | Resultado |
| --- | ---: |
| Imágenes | 135 |
| Exactitud top-1 | 96.30 % |
| F1 macro | 96.17 % |
| Resultados aceptados con umbral 0.95 | 128 |
| Exactitud entre aceptados | 99.22 % |
| Casos no concluyentes | 7 |

Pestalotiopsis obtuvo 26/26 aciertos en esta prueba. Es un resultado
prometedor, no una garantía clínica: el conjunto de esa clase es pequeño y
las fotografías proceden de Bangladesh. Antes de producción debe evaluarse
con fotos de fincas y teléfonos usados realmente en Guatemala.

## Gráficas

- `graficas/01_distribucion_dataset.png`
- `graficas/02_matriz_confusion.png`
- `graficas/03_metricas_por_clase.png`
- `graficas/04_calibracion_umbral.png`
- `graficas/05_curvas_entrenamiento.png`

Los reportes completos y las predicciones individuales están en
`test_report.json`, `test_predictions.csv`, `val_report.json` y
`val_predictions.csv`. La evaluación de la versión TFLite está en
`ml/reports/litert_v2` y coincide con el modelo PyTorch: 130 aciertos de 135.

## Integración móvil

El orden de salida del modelo es:

1. `cordana`
2. `pestalotiopsis`
3. `saludable`
4. `sigatoka`

La app sigue ejecutando primero el filtro que verifica que la foto sea una
hoja de banano. Si pasa el filtro, el diagnóstico v2 calcula las cuatro
probabilidades localmente. Cuando la confianza principal es menor a 0.95, se
muestra `Resultado no concluyente`.

El JSON enviado al backend ahora incluye `pestalotiopsis` dentro de
`diagnostico.probabilidades` y puede enviar `PESTALOTIOPSIS` en
`diagnostico.clase_predicha`.

Este resultado es orientativo y no sustituye la evaluación de un profesional
agrícola o un análisis de laboratorio.
