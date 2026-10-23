# LEEME PRIMERO — AgroVida Pestalotiopsis

Este paquete contiene todo el código y la estructura necesarios para entrenar
el experimento en Google Colab. Las fotografías anotadas no se incluyen porque
las cajas deben dibujarse y revisarse manualmente.

## Archivos del paquete

- `agrovida_pestalotiopsis_yolov8_colab.ipynb`: cuaderno que se abre en Colab.
- `README.md`: objetivo, fuente, reglas de anotación y criterios de
  evaluación.
- `colab_requirements.txt`: versiones utilizadas por el cuaderno.
- `pestalotiopsis_yolo_template.zip`: ejemplo de la estructura que debe tener
  el conjunto anotado.

## Archivos que subirás realmente

### A Google Colab

Abra `agrovida_pestalotiopsis_yolov8_colab.ipynb` desde Google Colab. Puede hacerlo
desde **Archivo > Subir cuaderno**.

### A Google Drive

El cuaderno buscará este archivo:

```text
Mi unidad/AgroVida/Pestalotiopsis/pestalotiopsis_yolo.zip
```

`pestalotiopsis_yolo.zip` será la exportación final de las anotaciones, no la
plantilla vacía incluida en este paquete.

## Orden completo

1. Descargar `Original Set` de BananaLSD:
   https://data.mendeley.com/datasets/9tb7k297ff/1
2. Seleccionar fotografías originales de Pestalotiopsis y hojas saludables.
3. Crear un proyecto en CVAT con una sola etiqueta: `pestalotiopsis`.
4. Dibujar cajas únicamente sobre lesiones claras.
5. Dejar las hojas saludables sin cajas.
6. Separar por planta o sesión en `train`, `val` y `test`.
7. Exportar en formato `Ultralytics YOLO Detection`.
8. Comprobar que la exportación siga la estructura de la plantilla.
9. Comprimirla con el nombre `pestalotiopsis_yolo.zip`.
10. Subirla a la carpeta de Google Drive indicada arriba.
11. Ejecutar todas las celdas del cuaderno en orden.

## Importante

- No utilizar `Augmented Set`.
- No poner fotografías casi idénticas en subconjuntos diferentes.
- No modificar el conjunto de prueba después de revisar sus resultados.
- No integrar el modelo en Flutter solamente porque el entrenamiento termine.
- Primero revisar falsos positivos, falsos negativos y fotografías externas.
