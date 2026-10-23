# Arquitectura de AgroVida Móvil

La aplicación está organizada para separar el arranque, la infraestructura,
la lógica de cada pantalla y sus componentes visuales. La reorganización no
cambia los contratos JSON ni el funcionamiento de la aplicación.

## Carpetas principales

```text
lib/
  main.dart                 Inicio mínimo de Flutter
  app/                      Aplicación, dependencias y sesión
  core/                     Componentes compartidos de infraestructura
  config/                   URLs de la API
  data/                     Repositorios remotos y locales
  models/                   Entidades de la aplicación
  services/                 Calidad de imagen y modelos de IA
  state/                    Estado de terrenos, actividades y observaciones
  screens/                  Pantallas y componentes por funcionalidad
  theme/                    Colores, tipografía y estilos
  widgets/                  Componentes reutilizados por varias pantallas
```

## Arranque y sesión

- `main.dart` únicamente configura Flutter y abre `AgroVidaApp`.
- `app/agrovida_app.dart` define el tema y la aplicación.
- `app/app_entry.dart` crea los repositorios, restaura la sesión y decide si
  debe mostrarse splash, login o la aplicación principal.

## Respuestas del servidor

`core/network/api_response_parser.dart` contiene una sola implementación para:

- decodificar UTF-8 o Latin-1;
- detectar respuestas HTML de ngrok/PHP;
- leer `success`, `ok`, `status` y `estado`;
- obtener mensajes de error del backend.

Los repositorios de Login, Parcelas, Actividades y Diagnóstico utilizan estas
mismas reglas.

## Pantallas separadas por funcionalidad

### Diagnóstico

`screens/diagnostico_page.dart` conserva el flujo y estado. Sus componentes se
encuentran en `screens/diagnostico/`:

- cabecera y pasos;
- selección de parcela, captura y vista previa;
- calidad y validación de hoja;
- resultado y probabilidades;
- guardado en servidor;
- avisos y componentes auxiliares.

### Mapa

`screens/mapa_page.dart` configura el mapa y conserva su estado. La selección,
los paneles, controles y acciones están en `screens/mapa/`.

### Inicio y terrenos

Las pantallas principales conservan el flujo de usuario y sus tarjetas están
separadas en:

- `screens/inicio/`;
- `screens/terrenos/`;
- `screens/terreno_detalle/`.

## Pruebas

La carpeta `test/` no forma parte del APK ni de la aplicación instalada. Se
conserva para comprobar que una reorganización no cambie el login, los JSON,
el mapa, las parcelas o el diagnóstico.

## Archivos grandes de inteligencia artificial

Los datasets, entrenamientos y pesos de trabajo permanecen en `ml/` y están
separados de los modelos que usa la aplicación. Flutter solamente empaqueta
los archivos declarados en `pubspec.yaml`, actualmente:

- `assets/models/agrovida_banano_v2.tflite`;
- `assets/models/agrovida_banana_leaf_gate_v1.tflite`.
