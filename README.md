# RMp — RIFT MOTOR PROTOCOL

**Prototipo de carreras arcade futuristas en 3D · Nah086 · v0.2.0**

*El asfalto termina. La ciudad no.*

En 2178, las corporaciones compiten sobre tres circuitos magnéticos construidos sobre metrópolis inundadas de lluvia y luces. Pilota un chasis de iones y domina la energía para llegar a la meta.

## Arquitectura y bucle principal

Leer primero [Arquitectura del prototipo](docs/ARCHITECTURE.md). Godot 4.7.2 / GDScript, representación 3D real con el renderer de compatibilidad (OpenGL). Toda la geometría, los vehículos, la ciudad y el audio son originales; no se emplean archivos de otros juegos.

```text
RMp/
├── project.godot
├── scenes/main.tscn
├── scripts/
│   ├── catalog.gd        Seis perfiles de vehículo y tres circuitos
│   ├── track.gd          Recorrido, frames, módulos y atajos reales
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

## Contenido de v0.2.0 — Hyper Routes

**Garaje y selector de circuitos:** elige el coche, inspecciona el modelo original en 3D, consulta velocidad y manejo y selecciona la pista. Ratón, flechas o cruceta; Enter/A confirma y Esc/B regresa.

| Circuito | Longitud | Atajo | Ahorro por vuelta | Entrada |
| --- | ---: | --- | ---: | --- |
| Distrito 09 | 3,877 m | Ramal Fantasma | 94 m | derecha |
| Puerto Cromo | 4,215 m | Vía de Carga | 258 m | izquierda |
| Nébula Alta | 4,648 m | Corte Orbital | 251 m | derecha |

Los atajos son spline 3D independiente, realmente más corta; no teletransportan ni conceden puntos artificiales. Los carriles son más estrechos, con un obstáculo dinámico adicional y placas de energía. Se señalizan antes de la bifurcación y aparecen en dorado en el minimapa. Cada vehículo puede configurarse de forma independiente.

| Marca de referencia | Concepto original | Turbo máximo del juego | Ventaja |
| --- | --- | ---: | --- |
| Ferrari | Rosso Ion | 475 km/h | Equilibrio |
| Lamborghini | Vortex | 493 km/h | Velocidad punta |
| Porsche | Aeon GT | 461 km/h | Manejo |
| Nissan | N-Flux | 468 km/h | Aceleración |
| BMW | M-Arc | 472 km/h | Control/eficiencia |
| Toyota | Apex Nova | 457 km/h | Eficiencia de turbo |

Los nombres de marcas son referencias descriptivas; los seis prototipos, carrocerías, liveries y datos de juego son ficticios y originales. No se reproducen modelos comerciales, no se emplean logos, y no existe afiliación ni licencia oficial de los fabricantes. Las velocidades y estadísticas son arcade, no datos de automóviles reales.


**Pulido visual:** iluminación de pista mejorada con reflejo de neón, cámara más cercana, estelas unidas a los propulsores y lluvia más sutil. El motor de conducción sigue intacto.

- Tres recorridos cerrados de 3,877, 4,215 y 4,648 m por vuelta, con distintas geometrías y entornos.
- Loop vertical helicoidal, peraltes y cambios de nivel, túnel de energía, bifurcación de bonus y sección de cristal.
- Salto de 40 m con asistencia magnética. Bordes luminosos para anticipar la trazada.
- Seis pilotos: el jugador y cinco IA. Carrera de tres vueltas, clasificación, cronómetro, pausa y revancha.
- Motor cinemático en marco local de pista, turbo de hasta 137 m/s (493 km/h, Vortex), rebufo, drift, regeneración de energía, impacto contra obstáculos y recuperación tras salir de pista.
- Metrópolis nocturna, publicidad holográfica original, materiales húmedos metálicos, neón cian/magenta/ámbar, chispas y estelas, FOV dinámico y desenfoque radial aproximado.
- Música instrumental original **District 09 / Overdrive** a 152 BPM. Dos capas sincronizadas, bajo con envolvente tipo sidechain, percusión y arpegios; filtro y mezcla varían con velocidad y carga lateral. Motor, drift y turbo reactivos.

### Recomendaciones de estrategia

Mantén W para acelerar. No mantengas A/D continuamente: la dirección cambia la posición lateral respecto a la pista, que guía la orientación del vehículo. Usa golpes cortos de dirección y Shift para derrapar. Colócate detrás de un rival para cargar energía por rebufo. El centro de las placas ámbar recarga y acelera. Al acercarte a la bifurcación, entra por el lado indicado por el HUD (izquierda en Puerto Cromo, derecha en los otros) para elegir el atajo.

## Desarrollo

Instala [Godot 4.7.2](https://godotengine.org/download/), importa project.godot y pulsa F6/F5 (escena main). Los archivos OGG ya están incluidos.

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_physics.gd
godot --headless --path . -- --self-test
```

El segundo comando comprueba el marco de pista, loop, turbo, rebufo, giro, ramal, impactos, recuperación y frenado. El tercero ejecuta tres carreras automatizadas completas de tres vueltas con seis vehículos, usando la escena del juego. CI exporta Windows y prueba el paquete.

La distribución usa licencias de componentes de Godot según sus términos MIT; la documentación de terceros se suministra con el paquete de compilación. Los diseños, las pistas, el nombre, los textos y la banda sonora de RMp son creación original del proyecto. No es una reproducción de un circuito, vehículo o personaje de una franquicia existente.

## Límites del prototipo

El modelo de conducción es magnético/cinemático, no simulación física realista de neumáticos. La caída y el salto siguen trayectorias arcade asistidas. El atajo usa una trayectoria de menor distancia física y progreso canónico común para vueltas/posiciones. Tres circuitos, un modo de carrera offline; sin multijugador, editor visual ni campaña todavía. La lluvia y el motion blur son efectos de pantalla, no simulación meteorológica ni blur temporal por vector de movimiento. El rendimiento depende del equipo y puede reducirse desactivando los efectos con O.
