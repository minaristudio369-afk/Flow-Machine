# Flow Machine - Manual Tecnico

Referencia completa del runtime gratuito de Flow Machine. Para una vision general breve mira el
[README](../README.md). Version en ingles: [`manual_en.md`](manual_en.md).

## Contenido

1. [Vision general](#vision-general)
2. [Instalacion y ajustes del proyecto](#instalacion-y-ajustes-del-proyecto)
3. [Conceptos base](#conceptos-base)
4. [Director de animaciones](#director-de-animaciones)
5. [Maquina de contexto](#maquina-de-contexto)
6. [Acciones y combos](#acciones-y-combos)
7. [Receta de personaje completo](#receta-de-personaje-completo)
8. [Consejos y trampas](#consejos-y-trampas)

## Vision general

Flow Machine es un unico addon con cuatro modulos desacoplados:

- **core**: base compartida (`FlowLog`, `FlowActor`, `FlowCharacterBody2D`, `FlowTagSet`).
- **director**: `FlowAnimationDirector`, un arbitro por prioridad y contexto para las peticiones de
  animacion.
- **context**: `FlowContextMachine`, una maquina de estados basada en etiquetas.
- **actions**: `FlowAction` y `FlowActionQueue`, movimientos discretos y una cola de combos.

Los modulos nunca se referencian entre si. Se coordinan solo a traves de etiquetas de contexto
(`StringName`), asi que podes usar un modulo solo o los tres juntos. Los datos viven en Resources que
editas en el Inspector; solo escribis codigo para el comportamiento propio (el movimiento de un estado,
el efecto de una accion).

## Instalacion y ajustes del proyecto

1. Copia `addons/flow_machine/` dentro de tu proyecto.
2. Activa **Flow Machine** en `Proyecto > Ajustes del Proyecto > Plugins`.

Activar el plugin declara dos ajustes de proyecto opcionales:

- `flow/tag_set` (String, ruta de archivo): apunta a tu recurso `FlowTagSet`. Alimenta los desplegables de etiquetas en todos los campos de Flow.
- `flow/debug_enabled` (bool, por defecto `false`): activa la salida de `FlowLog`. Apagado por defecto
  para que un juego publicado quede en silencio.

## Conceptos base

### Etiquetas de contexto

Una etiqueta de contexto es un `StringName` como `&"grounded"` o `&"airborne"`. Es el unico vocabulario
que comparten los tres modulos: la etiqueta actual de la maquina, los contextos validos de las entradas
de animacion y los contextos permitidos de las acciones usan los mismos nombres. Nada obliga a respetar
el vocabulario en tiempo de ejecucion, asi que un error de tipeo rompe la coordinacion en silencio. Usa
un `FlowTagSet` para evitarlo.

### FlowTagSet (vocabulario del proyecto)

`FlowTagSet` es un Resource con `tags: Array[StringName]`. Crea uno, lista tus etiquetas, y apunta el
ajuste `flow/tag_set` hacia el. Cada campo de etiqueta en Flow pasa a ser un desplegable de esa lista,
sin dejar de permitirte escribir una etiqueta nueva. `FlowContextMachine` ademas muestra avisos en el
editor para etiquetas que no esten en el set.

API util:

- `has_tag(tag) -> bool`
- `FlowTagSet.get_project_tag_set() -> FlowTagSet` (estatico, carga el indicado por el ajuste).

### El contrato del actor (FlowActor)

La maquina de contexto y las acciones operan sobre un "actor" con tipado por pato (duck typing).
Cualquier objeto que exponga los siguientes metodos funciona, asi que no necesitas heredar de una clase
base:

- `get_velocity() -> Vector2`, `set_velocity(v: Vector2)`
- `is_on_floor() -> bool`
- `get_facing() -> int` (1 = derecha, -1 = izquierda), `set_facing(dir: int)`

Un `CharacterBody2D` ya provee `get_velocity` / `set_velocity` / `is_on_floor` de forma nativa, asi que
solo el facing es propio. `FlowActor` (un RefCounted) documenta el contrato y sirve como base opcional.

### FlowCharacterBody2D (actor listo para usar)

`FlowCharacterBody2D` extiende `CharacterBody2D` e implementa toda la superficie del actor:
velocidad y suelo nativos mas `get_facing` / `set_facing` / `flip_facing`, respaldados por `_facing`.
Asigna su `sprite: AnimatedSprite2D` opcional para que se voltee automaticamente segun el facing.
Extiendelo para tu jugador o enemigo y escribi solo movimiento y comportamiento.

### FlowLog

`FlowLog` es un logger estatico opcional. El codigo de Flow nunca imprime salvo que `flow/debug_enabled`
sea true. En tu propio codigo podes llamar `FlowLog.from(get_script(), "mensaje")` o alternarlo en
tiempo de ejecucion con `FlowLog.set_enabled(true)`.

## Director de animaciones

### FlowAnimationDirector (Node)

Muchas fuentes pueden pedir una animacion cada frame. El director decide que se reproduce realmente,
segun la prioridad de cada animacion y la etiqueta de contexto actual.

Propiedades:

- `library: FlowAnimationLibrary`: las animaciones que conoce.
- `animated_sprite_path: NodePath`: un `AnimatedSprite2D` a manejar con el backend incluido.
- `interchangeable_priority_threshold: int` (por defecto 2): las peticiones de igual prioridad en o por
  debajo de este valor intercambian de forma fluida en vez de rechazarse.

Arbitraje, cuando llega una peticion:

1. Si la animacion no esta en la libreria, se rechaza.
2. Si la animacion no es valida en el contexto actual, se ignora en silencio.
3. Si no hay nada reproduciendose, se reproduce.
4. Si la peticion tiene mayor prioridad que lo que suena, interrumpe.
5. Si es de igual prioridad y en o por debajo del umbral, intercambia fluido (idle a walk, por ejemplo).
6. En otro caso se rechaza (bloqueo por prioridad).

Metodos clave:

- `request(animation_name, requester = null)`: pedir reproducir una animacion. El requester opcional es cualquier objeto; si tiene `on_animation_interrupted()` se le avisa al ser interrumpido.
- `set_context(tag)`: actualizar la etiqueta de contexto activa (normalmente la maneja una maquina de contexto).
- `stop()`, `current_animation()`, `is_playing()`, `current_context()`.
- `set_backend(backend)`: manejar algo distinto a un `AnimatedSprite2D` (ver Backends).

Señales: `animation_started(name)`, `animation_finished(name)`, `animation_rejected(name, reason)`,
`animation_interrupted(previous, next)`.

### FlowAnimationLibrary y FlowAnimationEntry

`FlowAnimationLibrary` contiene `entries: Array[FlowAnimationEntry]` y ofrece `get_by_name(name)` y
`has(name)` (cacheado por nombre). Si mutas `entries` por codigo sin disparar la senal `changed` del
recurso, llama `invalidate()` para refrescar la busqueda.

`FlowAnimationEntry`:

- `name: StringName`: debe coincidir con una animacion que el backend pueda reproducir (un nombre de
  animacion de `SpriteFrames`).
- `priority: int`: mayor interrumpe a menor.
- `context_tags: Array[StringName]`: contextos en los que esta animacion es valida. Vacio = valida en
  todos lados.

### Backends

El director solo decide que animacion deberia sonar; reproducirla se delega a un `FlowAnimationBackend`.
El `FlowAnimatedSprite2DBackend` incluido maneja un `AnimatedSprite2D` y reenvia su finalizacion natural como la senal `finished` del backend.
Para manejar un `AnimationPlayer` o cualquier otra cosa, crea una subclase de `FlowAnimationBackend` (implementa `play`, `stop`, `has`, y emite `finished` cuando una animacion no ciclica termina) y llama `director.set_backend(tu_backend)` por codigo.

## Maquina de contexto

### FlowContextMachine (Node)

Una maquina de estados por etiquetas. En cada tick evalua las transiciones (primero la lista any-state,
luego la del estado actual) y cambia con la primera guarda que se cumple, luego actualiza el estado
activo.

Propiedades:

- `states: Array[FlowContextState]`: los estados que administra. Cada uno necesita un `tag` unico.
- `any_state_transitions: Array[FlowTransition]`: se evaluan cada tick sin importar el estado activo, antes de las transiciones propias del estado. Es el patron "decidir el estado desde la fisica cada frame" como una lista ordenada tipo prioridad (gana la primera coincidencia).
- `initial_tag: StringName`: el estado inicial (por defecto el primero).
- `actor_path: NodePath`: el nodo pasado a estados y condiciones como actor. Vacio = el padre de la maquina.
- `director_path: NodePath`: un nodo opcional con `set_context(tag)` (un `FlowAnimationDirector`) que se mantiene sincronizado en cada cambio de estado. Conectalo para que las animaciones sigan al contexto.
- `tick_mode`: `PHYSICS` (por defecto), `IDLE` o `MANUAL` (tú llamas `update(delta)`).
- `auto_start: bool` (por defecto true): arranca en ready. Ponlo en false cuando configuras estados por codigo, luego llama `start()`.

Metodos clave: `start()`, `update(delta)`, `change_state(tag)`, `current_tag()`, `current_state()`, `is_in(tag)`, `has_started()`.
Señales: `state_entered(tag)`, `state_exited(tag)`, `state_changed(from, to`.

Validacion en editor: `_get_configuration_warnings()` marca etiquetas vacias o duplicadas, transiciones a etiquetas desconocidas, un initial_tag que no esta entre los estados, y etiquetas que no estan en el `FlowTagSet` del proyecto.

### FlowContextState (Resource, se hereda)

Un estado es un contexto. Crea una subclase de `FlowContextState` y sobreescribe el ciclo de vida:

- `enter()`: al volverse activo el estado.
- `exit()`: al dejar de estar activo.
- `update(delta)`: cada tick mientras esta activo. Aca lees input, aplicas velocidad a traves del actor, y pedis la animacion ambiente del estado.

Configura `tag` y `transitions` en el Inspector. Llega al personaje con `actor()` y a la maquina con `machine()`. Una instancia de estado pertenece a una sola maquina (puede tener variables de trabajo por estado), asi que no compartas un mismo recurso de estado entre dos maquinas.

```gdscript
@tool
extends FlowContextState
class_name GroundedState

@export var walk_speed := 150.0

func update(delta: float) -> void:
    var body := actor()
    var dir := Input.get_axis("move_left", "move_right")
    var vel := body.get_velocity()
    vel.x = dir * walk_speed
    body.set_velocity(vel)
    if dir != 0:
        body.set_facing(int(sign(dir)))
    # Aca puedes pedir "walk" o "idle" a traves de tu director
```

### FlowTransition y condiciones

`FlowTransition` tiene `to_tag: StringName` y `condition: FlowCondition`. Dispara cuando la condicion devuelve true. Una condicion nula nunca dispara. Las condiciones se consultan cada tick (no son señales ni eventos).

Tres tipos de condicion:

- `FlowMethodCondition` (sin codigo): llama a un metodo booleano sin argumentos del actor, por ejemplo `is_on_floor`. Marca `negate` para invertir. Cubre la mayoria de chequeos de fisica y estado.
- `FlowCallableCondition` (codigo): evalua un `Callable(actor) -> bool`. Construyelo por codigo con `FlowCallableCondition.create(func(actor): return actor.velocity.y > 0.0)`. Util para closures.
- Una subclase propia de `FlowCondition` (codigo): sobreescribe `evaluate(actor) -> bool` para una guarda reutilizable con sus propios parametros exportados.

## Acciones y combos

### FlowAction (Resource, se hereda)

Un movimiento discreto (una patada, un giro, un ataque). Propiedades:

- `id: StringName`: se encola y se busca por esto.
- `animation: StringName`: la animacion que pide. Deberia ser no ciclica (ver Trampas).
- `context_tags: Array[StringName]`: contextos en los que puede correr. Vacio = cualquier contexto.
- `horizontal_impulse`, `vertical_impulse`: impulso por defecto opcional (consciente del facing en X).

Sobreescribe los ganchos del ciclo de vida para la logica: `on_start()`, `on_end()`, `on_interrupted()`, `on_rejected(reason)`. La cola los maneja desde las señales de animacion del director, asi que la fisica de una accion queda en sync con su animacion. Llega al personaje con `actor()`.

Ayudas de impulso:

- `apply_default_impulse()`: aplica `horizontal_impulse` / `vertical_impulse`.
- `apply_impulse(h, v, facing_aware = true, blend = 0.5)`: la X se acerca al objetivo consciente del
  facing segun `blend` (0 mantiene la X actual, 1 la fija), la Y se setea directo.
- `get_simulated_impulse(facing)`: el impulso resultante sin tocar al actor (para vistas previas).

### FlowActionRegistry (Resource)

Contiene `actions: Array[FlowAction]` y ofrece `get_by_id(id)` y `has(id)` (cacheado por id). Llama `invalidate()` si mutas `actions` por codigo sin emitir `changed`.

### FlowActionQueue (Node)

Ejecuta acciones encoladas de a una, filtradas por contexto y guiadas por la animacion.

Propiedades:

- `registry: FlowActionRegistry`: acciones encolables por id.
- `director_path: NodePath`: `FlowAnimationDirector` opcional que reproduce las animaciones de la accion.
- `context_machine_path: NodePath`: `FlowContextMachine` opcional usado para filtrar acciones por contexto.
- `actor_path: NodePath`: el actor inyectado en las acciones (vacio = el padre de la cola).
- `auto_update: bool` (por defecto true): procesa la cola cada frame.

Metodos clave:

- `enqueue(action)`, `enqueue_by_id(id)`: agregar a la cola.
- `clear()`: vaciar la cola pendiente (no detiene la accion en curso).
- `abort_current()`: forzar el fin de la accion en curso (tratada como interrumpida) y liberar la cola.
  Usalo para cancelar un movimiento o para recuperarte de una accion ciclica.
- `update()`, `is_executing()`, `is_empty()`, `size()`, `current_action()`.

Señales: `action_started(id)`, `action_finished(id)`, `action_rejected(id, reason)`, `queue_emptied`.

Modos degradados: sin director, las acciones corren al instante (`on_start` y luego `on_end`). Sin maquina de contexto, toda accion es ejecutable en cualquier contexto.

## Receta de personaje completo

Estructura de nodos para un personaje de plataformas:

```
Player (FlowCharacterBody2D)   # o un CharacterBody2D que implemente la superficie del actor
├── Sprite (AnimatedSprite2D)
├── Collision (CollisionShape2D)
├── Director (FlowAnimationDirector)   library seteada, animated_sprite_path -> ../Sprite
├── ContextMachine (FlowContextMachine)  states seteados, director_path -> ../Director
└── ActionQueue (FlowActionQueue)        registry seteado, director_path -> ../Director,
                                          context_machine_path -> ../ContextMachine
```

Conectar los NodePath entre los nodos Flow es lo que hace funcionar la animacion por contexto y el filtrado de acciones. En codigo, el controlador tipico es delgado:

```gdscript
extends FlowCharacterBody2D

@export var machine: FlowContextMachine

func _ready() -> void:
    machine.start()

func _physics_process(delta: float) -> void:
    machine.update(delta)   # el estado activo aplica la velocidad
    move_and_slide()        # luego nos movemos
```

Los estados son dueños del movimiento y de que animacion ambiente pedir; la cola maneja los movimientos especiales.

## Consejos y trampas

- **Conecta los NodePath.** Un `director_path` vacio en la maquina hace que las animaciones ignoren el contexto. El panel de pago Studio tiene un ayudante Auto-wire; a mano, ponelos en el Inspector.
- **Las animaciones de accion deben ser no ciclicas.** La cola termina una accion con la senal de fin natural del director, que una animacion ciclica nunca emite. Usa una animacion no ciclica, o llama `abort_current()`.
- **No compartas un recurso de estado entre dos maquinas.** Los estados pueden tener variables por estado.
- **Configuras por codigo? Pon `auto_start = false`.** Arma `states` primero, luego llama `machine.start()`.
- **Evita errores de tipeo en etiquetas.** Crea un `FlowTagSet` y apunta `flow/tag_set` hacia el, asi los campos de etiqueta son desplegables y la maquina avisa de etiquetas desconocidas.
- **Metodos nativos de CharacterBody2D.** `get_velocity` / `set_velocity` / `is_on_floor` son nativos. No los sobreescribas; solo el facing es propio.
