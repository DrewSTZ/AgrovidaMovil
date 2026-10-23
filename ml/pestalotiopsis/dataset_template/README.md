# Plantilla del conjunto anotado

Reemplace los archivos `.gitkeep` con las imágenes y etiquetas exportadas.

Cada imagen debe tener un archivo `.txt` del mismo nombre en la carpeta
equivalente de `labels`. En una hoja saludable ese archivo permanece vacío.

Ejemplo:

```text
images/train/hoja_001.jpg
labels/train/hoja_001.txt
```

Una caja de la clase Pestalotiopsis utiliza:

```text
0 centro_x centro_y ancho alto
```

Las coordenadas deben estar normalizadas entre 0 y 1.
