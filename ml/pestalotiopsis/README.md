# AgroVida — detector experimental de Pestalotiopsis

Este experimento se mantiene separado del diagnóstico que ya utiliza la
aplicación. Su objetivo es aprender el flujo completo de un proyecto de visión
artificial: selección de fotografías originales, anotación manual, entrenamiento
en Google Colab, evaluación y exportación. No se integra en Flutter hasta que el
modelo alcance resultados aceptables con fotografías que nunca vio durante el
entrenamiento.

## Decisión del experimento

- **Enfermedad:** Pestalotiopsis en hoja de banano.
- **Tarea:** detección de lesiones con cajas delimitadoras.
- **Clase inicial:** `pestalotiopsis`.
- **Modelo inicial:** `YOLOv8n` de detección, por su tamaño reducido y porque
  después puede exportarse a TFLite.
- **Fuente:** Banana Leaf Spot Diseases (BananaLSD), versión 1,
  DOI `10.17632/9tb7k297ff.1`.
- **Licencia declarada por la fuente:** CC BY 4.0.
- **Conjunto que se utilizará:** únicamente `Original Set`. El conjunto
  aumentado no debe utilizarse para construir la prueba.

La fuente contiene 937 imágenes originales tomadas con teléfonos en campos de
Bangladesh y presenta cuatro clases generales: Sigatoka, Cordana,
Pestalotiopsis y hoja saludable. Aunque las carpetas indican la clase general
de cada fotografía, **no utilizaremos esas carpetas como anotaciones de
detección**. Dibujaremos y revisaremos nuestras propias cajas alrededor de las
zonas con síntomas.

Fuente oficial:
https://data.mendeley.com/datasets/9tb7k297ff/1

## Por qué no se agrega directamente al clasificador actual

El modelo actual clasifica la fotografía completa entre Cordana, Sigatoka y
hoja saludable. Este segundo experimento responderá una pregunta diferente:
"¿dónde hay una zona visualmente compatible con Pestalotiopsis?". Mezclar ambas
tareas antes de evaluarlas dificultaría saber qué modelo está fallando.

Si el detector funciona, más adelante la aplicación podrá ejecutar:

1. validación de calidad de la fotografía;
2. validación de que la imagen contiene una hoja de banano;
3. detector de Pestalotiopsis;
4. clasificador actual para Cordana, Sigatoka o saludable;
5. resultado no concluyente cuando exista conflicto o poca confianza.

## Fase 1 — selección de fotografías

1. Descargar BananaLSD desde Mendeley.
2. Conservar únicamente fotografías del `Original Set`.
3. Preparar un primer lote manejable:
   - entre 250 y 400 imágenes de Pestalotiopsis;
   - entre 150 y 250 imágenes saludables como ejemplos negativos;
   - si hay varias tomas casi idénticas de una misma hoja, conservarlas juntas
     en el mismo subconjunto.
4. No usar imágenes aumentadas, capturas de pantalla ni fotografías obtenidas
   de búsquedas web sin licencia comprobable.

Las imágenes saludables son negativas válidas: deben permanecer sin ninguna
caja. Ayudan a que el detector aprenda que una hoja no siempre contiene una
lesión.

## Fase 2 — protocolo de anotación manual

Se recomienda usar CVAT y exportar en formato **Ultralytics YOLO Detection**.
Crear una sola etiqueta: `pestalotiopsis`.

Reglas de anotación:

1. Dibujar una caja ajustada alrededor de cada lesión o grupo continuo de
   lesiones claramente visible.
2. No encerrar toda la hoja cuando el síntoma ocupa solamente una región.
3. Separar en dos cajas las lesiones que estén visualmente separadas.
4. No etiquetar sombras, reflejos, roturas, bordes secos ni suciedad como
   Pestalotiopsis.
5. Dejar sin caja las fotografías saludables.
6. Excluir fotografías ambiguas; no adivinar la enfermedad.
7. Revisar una segunda vez al menos el 20 % de las imágenes.
8. Pedir validación a una persona con conocimiento agrícola antes de tratar el
   resultado como un diagnóstico.

## División correcta

Utilizar aproximadamente:

- 70 % entrenamiento;
- 15 % validación;
- 15 % prueba.

Fotografías de la misma hoja, planta o sesión deben permanecer en el mismo
subconjunto. El conjunto de prueba se reserva desde el inicio y no se utiliza
para cambiar cajas, umbrales o parámetros de entrenamiento.

Estructura que espera el cuaderno:

```text
pestalotiopsis_yolo/
  data.yaml
  images/
    train/
    val/
    test/
  labels/
    train/
    val/
    test/
```

Cada imagen positiva tendrá un archivo `.txt` con el mismo nombre. Cada línea
usa el formato YOLO:

```text
0 centro_x centro_y ancho alto
```

Las cuatro coordenadas están normalizadas entre 0 y 1. Las imágenes negativas
pueden tener un archivo `.txt` vacío.

## Fase 3 — entrenamiento en Colab

El cuaderno se encuentra en:

```text
ml/notebooks/agrovida_pestalotiopsis_yolov8_colab.ipynb
```

Antes de ejecutarlo:

1. exportar las anotaciones como un ZIP con la estructura anterior;
2. nombrarlo `pestalotiopsis_yolo.zip`;
3. subirlo a `Mi unidad/AgroVida/Pestalotiopsis/` en Google Drive;
4. abrir el cuaderno en Google Colab;
5. seleccionar un entorno con GPU;
6. ejecutar las celdas en orden.

El cuaderno valida las etiquetas, muestra ejemplos con cajas, entrena el
modelo, evalúa el conjunto de prueba y exporta una primera versión TFLite.

## Métricas que se revisarán

No se aprobará el modelo solamente por una cifra global. Se revisarán:

- precisión;
- sensibilidad o `recall`;
- `mAP50`;
- `mAP50-95`;
- falsos positivos sobre hojas saludables;
- falsos negativos sobre lesiones visibles;
- ejemplos reales de aciertos y errores.

La decisión de integrarlo en AgroVida se tomará después de probarlo con
fotografías externas tomadas en Guatemala. El resultado seguirá siendo
orientativo y no sustituirá una evaluación profesional o de laboratorio.
