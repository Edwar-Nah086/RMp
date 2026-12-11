# Diseño técnico — RMp 0.2.0

## Objetivo y alcance

Probar el vértigo de las carreras aéreas y una conducción legible por encima de 300 km/h. El catálogo contiene Distrito 09 (3,877 m), Puerto Cromo (4,215 m) y Nébula Alta (4,648 m), cada uno con una curva 3D, entorno y atajo propios. La pista, sus coches y el arte de ciudad se construyen matemáticamente en Godot. No se usan assets ni trazados de franquicias externas.

## Componentes

| Módulo | Responsabilidad |
|---|---|
| `catalog.gd` | Seis referencias de marcas, conceptos ficticios, estadísticas arcade y selector de tres trazados. |
| `track.gd` | Spline Catmull-Rom cerrada, remuestreo casi uniforme de 4 m, tabla de longitud, marcos y zonas; rama alternativa. |
| `vehicle.gd` | Estado de cada piloto, integración longitudinal y lateral, energía, boost, rebufo, deriva, caída, pose 3D. No conoce el HUD ni la IA. |
| `race.gd` | Máquina de estados, controles, cinco IA, detección de obstáculos y contactos, clasificación y fin de carrera. Chases camera. |
| `world.gd` | Meshes de pista y chasis, materiales, instancias de edificios/ventanas, túneles, anuncios, objetos dinámicos. |
| `audio.gd` | Reproducción de stems OGG, mezcla y filtro en bus dedicado, efectos de motor vinculados a velocidad. |
| `hud.gd` | UI 2D holográfica sobre la escena, minimapa derivado de puntos reales. |
| `post.gdshader` | Aproximación de desenfoque radial, líneas de velocidad, lluvia y flash de impacto. |
| `tests/` | Pruebas del modelo sin GPU y simulación completa en escena. |

## Bucle de juego

```mermaid
flowchart TD
  M[Menú] --> G[Garaje]
  G --> S[Elegir circuito]
  S --> C[Cuenta regresiva]
  C --> R[Carrera]
  R --> I[Leer entrada y calcular IA]
  I --> V[Integrar velocidad energía posición]
  V --> O[Colisiones y zonas]
  O --> F[Evaluar meta y posición]
  F -->|No| R
  F -->|Sí| X[Resultados]
  R --> P[Pausa]
  P --> R
  X --> C
```

El ciclo de física se ejecuta a 60 Hz en `_physics_process(delta)`; la mezcla de audio y el HUD se actualizan en `_process(delta)`. La cámara interpola la pose local y su FOV cambia de 75 a ~91 grados. La UI no altera directamente nuestro simulador. Los tests pueden invocar la misma función `_simulate` con controles conocidos.

## Sistema de pista y gravedad

Cada módulo se representa con puntos de control en metros. Se remuestrea una trayectoria Catmull-Rom por distancia acumulada. Para cada muestra calculamos:

- Vector tangente unitario **forward**.
- Vector **up** mediante transporte paralelo entre tangentes, con corrección de torsión de cierre.
- Vector **right = forward × up** normalizado.
- Peralte de hasta ~44° según curvatura lateral.

La distancia longitudinal acumulada `progress` sirve tanto de marcador de vueltas como de coordenada del recorrido. `sample(progress, branch)` devuelve posición y orientación interpoladas. En el loop existe una zona donde la normal se invierte; no se usa una normal fija del mundo. Física arcade por adherencia magnética, así el coche no se cae del techo únicamente por gravedad.

El vehículo vive en coordenadas `(s, lane)` con velocidad longitudinal y lateral. Su pose mundial es:

```text
posición = center(s) + right(s) * lane + up(s) * altura
rotación = Basis(right, up, -forward) + giro de derrape
```

Se integra velocidad por aceleración, frenado, arrastre y componente gravitatoria sobre la pendiente. La dirección tiene inercia; la curvatura añade empuje lateral. El turbo consume energía, el centro de las placas y el rebufo la regeneran. Al sobrepasar el ancho, animación de caída durante 0,75 s y retorno al centro con velocidad reducida.

### Módulos de Distrito 09

- Recta de salida y placas ámbar.
- Salto asistido de 40 m, con hueco de pista y guías luminosas.
- Loop helicoidal de radio nominal 72 m y desplazamiento lateral (entrada y salida separadas).
- Túnel de iones.
- Curvas de alto peralte, panorámica de rascacielos.
- Ramal fantasma: trayectoria Bézier de menor longitud física entre bifurcación y reincorporación, con obstáculo dinámico y placas de energía.
- Pasarela translúcida y regreso a línea de meta.

## IA y obstáculos

Los rivales intentan alcanzar una velocidad objetivo distinta para cada piloto, corrigen lateralmente la trazada, buscan carriles vecinos cuando hay un coche cercano y evitan obstáculos por anticipación. El jugador puede aprovechar el rebufo a 9-75 m si comparte ramal y carril aproximado. Los obstáculos oscilan lateralmente con funciones sinusoidales, con una penalización limitada por cooldown para evitar colisiones múltiples en un único paso.

## Dirección de arte y audio

La calle es un material shader oscuro con patrón húmedo, líneas discontinuas y bordes emisivos, con mallas específicas para cristal. El mundo usa MultiMesh para instanciar miles de ventanas sin miles de nodos. La música original se diseñó con un ciclo armónico de ocho compases, dos capas instrumentales a 152 BPM sincronizadas, armónicos de bajo, sintetizadores y percusión electrónica. La intensidad combina velocidad, turbo y curvatura. El runtime contiene OGG; el generador Python y ffmpeg únicamente son opcionales para modificar los assets.

## Validación y evolución

- La prueba de física inspecciona continuidad, normal invertida, ortogonalidad, combinación de ramal, zona de aceleración, rebufo, turbo, derrape, choque, caída e integración de freno.
- La prueba integrada conduce tres vueltas con seis pilotos, comprueba que se recorren loop y ramal, HUD/cámara y que se alcanza más de 360 km/h.
- CI importa Godot, prueba la escena, obtiene capturas reales, exporta Windows x64 y verifica el ejecutable.

Prototipo ampliable: ajustar puntos de control y zonas para nuevas pistas; configurar chasis con perfiles de aceleración y manejo; añadir RigidBody3D o un modelo de neumáticos si luego se desea una física más realista; agregar menú de gráficos y multijugador en etapas independientes.


## Ampliación 0.2.0

- `Catalog.CARS` define el nombre ficticio, marca de referencia, geometría, color, límites de velocidad, aceleración, manejo y eficiencia por vehículo. El garaje genera la malla en un SubViewport independiente.
- `Catalog.COURSES` permite seleccionar los tres perfiles. Track.build(id) construye los puntos de control y longitudes independientes; la carrera reconstruye la ciudad y los coches al confirmar.
- El atajo se parametriza por su propia longitud física L_b. Su progreso común equivalente al tramo principal de longitud L_p avanza (v * dt) * L_p/L_b. Al llegar a la salida, el exceso de distancia continúa por la ruta principal. La proyección de entrada evita saltos de progreso; las pruebas verifican continuidad de extremos, progreso y crédito por completar el atajo.
- Dirección de entrada calculada según el lado real del ramal, ancho reducido, obstáculo móvil exclusivo, flecha y aviso del HUD. La IA puede aprovechar el mismo sistema.
- CI comprueba 57 casos y corre tres carreras completas, además de capturas del garaje, selector, tres circuitos, loop y atajo.
