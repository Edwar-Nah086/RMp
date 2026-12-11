# RMp — RIFT MOTOR PROTOCOL

**Prototipo de carreras arcade futuristas en 3D · Nah086 · v0.1.1**

*El asfalto termina. La ciudad no.*

En 2178, las corporaciones compiten sobre las azoteas de **Distrito 09**: un circuito magnético construido sobre una metrópolis inundada de lluvia y luces. Pilota un chasis de iones y domina la energía para llegar a la meta.

## Arquitectura y bucle principal

Leer primero [Arquitectura del prototipo](docs/ARCHITECTURE.md). Godot 4.7.2 / GDScript, representación 3D real con el renderer de compatibilidad (OpenGL). Toda la geometría, los vehículos, la ciudad y el audio son originales; no se emplean archivos de otros juegos.

```text
RMp/
├── project.godot
├── scenes/main.tscn
├── scripts/
│   ├── track.gd          Recorrido, frames, módulos y bifurcación
│   ├── vehicle.gd        Física arcade y estado del vehículo
│   ├── race.gd           IA, carrera, cámara y ciclo de juego
│   ├── world.gd          Geometría 3D, metrópolis, obstáculos, vehículos
│   ├── hud.gd            Interfaz holográfica y minimapa
│   ├── audio.gd          Dos capas musicales, filtro y motor
│   └── post.gdshader     Lluvia, desenfoque radial y líneas de velocidad
├── assets/audio/         Música original y efectos OGG
├── tools/make_audio.py   Generador opcional de los archivos OGG
├── tests/test_physics.gd Pruebas deterministas
└── docs/ARCHITECTURE.md
```

## Cómo jugar en Windows

1. Descarga **RMp-Windows-x64.zip** desde Releases y descomprímelo por completo.
2. Conserva **RMp.exe** y **RMp.pck** en la misma carpeta.
3. Ejecuta RMp.exe. No necesitas instalar Godot, Python o Internet.

El ejecutable no está firmado digitalmente. Se genera con la plantilla de exportación oficial de Godot. La versión de GitHub publica un SHA-256 para comprobar la integridad del ZIP.

| Acción | Teclado | Mando Xbox típico |
|---|---|---|
| Acelerar | W / ↑ | RT |
| Frenar | S / ↓ | LT |
| Dirección | A D / ← → | Stick izquierdo |
| Turbo | Espacio | A |
| Derrape | Shift | X |
| Iniciar / continuar | Enter | Start |
| Pausa | P / Esc | Start |
| Reiniciar | R | — |
| Silenciar | M | — |
| Efectos visuales | O | — |
| Pantalla completa | F11 | — |

## Contenido de v0.1.1

**Pulido visual:** iluminación de pista mejorada con reflejo de neón, cámara más cercana, estelas unidas a los propulsores y lluvia más sutil. El motor de conducción sigue intacto.

- **Distrito 09**: recorrido cerrado de 3,835 metros por vuelta, elevado sobre una ciudad generada proceduralmente.
- Loop vertical helicoidal, peraltes y cambios de nivel, túnel de energía, bifurcación de bonus y sección de cristal.
- Salto de 40 m con asistencia magnética. Bordes luminosos para anticipar la trazada.
- Seis pilotos: el jugador y cinco IA. Carrera de tres vueltas, clasificación, cronómetro, pausa y revancha.
- Motor cinemático en marco local de pista, turbo de hasta 130 m/s (468 km/h), rebufo, drift, regeneración de energía, impacto contra obstáculos y recuperación tras salir de pista.
- Metrópolis nocturna, publicidad holográfica original, materiales húmedos metálicos, neón cian/magenta/ámbar, chispas y estelas, FOV dinámico y desenfoque radial aproximado.
- Música instrumental original **District 09 / Overdrive** a 152 BPM. Dos capas sincronizadas, bajo con envolvente tipo sidechain, percusión y arpegios; filtro y mezcla varían con velocidad y carga lateral. Motor, drift y turbo reactivos.

### Recomendaciones de estrategia

Mantén W para acelerar. No mantengas A/D continuamente: la dirección cambia la posición lateral respecto a la pista, que guía la orientación del vehículo. Usa golpes cortos de dirección y Shift para derrapar. Colócate detrás de un rival para cargar energía por rebufo. El centro de las placas ámbar recarga y acelera. Al acercarte a la bifurcación, entra por el lado derecho marcado por el HUD para elegir el ramal.

## Desarrollo

Instala [Godot 4.7.2](https://godotengine.org/download/), importa project.godot y pulsa F6/F5 (escena main). Los archivos OGG ya están incluidos.

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_physics.gd
godot --headless --path . -- --self-test
```

El segundo comando comprueba el marco de pista, loop, turbo, rebufo, giro, ramal, impactos, recuperación y frenado. El tercero ejecuta una carrera automatizada completa de tres vueltas con seis vehículos, usando la escena del juego. CI exporta Windows y prueba el paquete.

La distribución usa licencias de componentes de Godot según sus términos MIT; la documentación de terceros se suministra con el paquete de compilación. Los diseños, las pistas, el nombre, los textos y la banda sonora de RMp son creación original del proyecto. No es una reproducción de un circuito, vehículo o personaje de una franquicia existente.

## Límites del prototipo

El modelo de conducción es magnético/cinemático, no simulación física realista de neumáticos. La caída y el salto siguen trayectorias arcade asistidas. El ramal utiliza el progreso común del circuito (con bonus de energía) y no convierte el juego en un simulador de navegación libre. Un circuito, un modo de carrera offline; sin multijugador, editor visual ni campaña todavía. La lluvia y el motion blur son efectos de pantalla, no simulación meteorológica ni blur temporal por vector de movimiento. El rendimiento depende del equipo y puede reducirse desactivando los efectos con O.
