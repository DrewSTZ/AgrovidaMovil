# Filtro de contenido de hojas de banano v1

Este modelo evita ejecutar el diagnóstico de enfermedades cuando la fotografía
no parece mostrar una hoja de banano.

## Datos

- Positivos: 1,773 imágenes de hojas de banano del dataset Mendeley
  `10.17632/hzttvh774g.1` (CC BY 4.0).
- Negativos vegetales: hojas de cinco cultivos del dataset Mendeley
  `10.17632/z6jp232g5j.1` (CC BY 4.0).
- Negativos generales: 1,000 imágenes candidatas de la división de validación
  de Open Images. Las imágenes se listan como CC BY 2.0; el manifiesto local
  conserva el identificador, la clase y la URL para revisar sus metadatos.

El dataset final está equilibrado:

| Subconjunto | Hoja de banano | Imagen inválida |
| --- | ---: | ---: |
| Entrenamiento | 1,296 | 1,296 |
| Validación | 239 | 239 |
| Prueba | 238 | 238 |

## Umbral y resultado

El umbral se seleccionó con validación y tiene un piso conservador de 0.90.
En la prueba separada del modelo móvil TFLite:

- 228 de 238 hojas de banano fueron aceptadas;
- 10 hojas se rechazaron por precaución;
- 0 de 238 imágenes inválidas fueron aceptadas;
- el modelo acertó la clase principal de las 476 imágenes, aunque la decisión
  final aplica el umbral conservador.

Los archivos `evaluation.json` y `litert/test_report.json` guardan las métricas
del modelo fuente y de la conversión móvil. Esta prueba no garantiza el mismo
resultado frente a todos los escenarios posibles. El siguiente paso de mejora
es recolectar falsos positivos y falsos rechazos reales de AgroVida y
reentrenar el filtro.

## Alcance

El filtro y el diagnóstico se ejecutan localmente en el teléfono. Este cambio
no implementa cola offline ni sincronización sin conexión para otros registros
de la aplicación.
