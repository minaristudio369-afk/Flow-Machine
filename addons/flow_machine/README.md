# Flow Machine

**Context-aware character behavior framework for Godot 4.**

Flow Machine is a single addon bundling four decoupled modules that cooperate to drive a character with
stateful movement plus special moves/combos (platformers, parkour, action games, beat-'em-ups):

| Module | Class(es) | What it does |
|---|---|---|
| **core** | `FlowLog`, `FlowActor`, `FlowTagSet` | Shared base: opt-in logging, the actor contract, and the project tag vocabulary. |
| **director** | `FlowAnimationDirector` | A priority + context **arbiter** for animation requests (interrupt / fluid swap / reject). Backend-agnostic. |
| **context** | `FlowContextMachine` | A **state machine** where states are tags (grounded, airborne, …) with configurable transition conditions. |
| **actions** | `FlowAction`, `FlowActionQueue` | Discrete **actions** (strategy pattern) with a lifecycle, plus a queue for combos gated by context. |

The modules never reference each other; they coordinate only through `StringName` **context tags**,
so you wire up just the nodes you need. Configure everything with Resources in the Inspector; write
code only for custom logic (a state's movement, an action's effect).

![Flow Machine architecture](docs/architecture.svg)

## Requirements

- Godot **4.4+** (developed and tested on 4.6).

## Install

1. Copy the `addons/flow_machine/` folder into your project (or install from the Godot Asset Library).
2. Enable **Flow Machine** in `Project → Project Settings → Plugins`.

That's it, one toggle. All public types appear in the Create Node / New Resource dialogs.

## Documentation

This README is the overview. The full technical manual (every class, property, and pattern) lives in
[`docs/`](docs/), in English and Spanish:

- [`docs/manual_en.md`](docs/manual_en.md)
- [`docs/manual_es.md`](docs/manual_es.md)

## Quickstart: the animation director

1. Add an `AnimatedSprite2D` with your animations and a `FlowAnimationDirector` node.
2. Create a `FlowAnimationLibrary` resource and fill its `entries` with `FlowAnimationEntry`s
   (`name`, `priority`, `context_tags`). Higher priority interrupts lower; equal low priority swaps
   fluidly (e.g. idle ↔ walk).
3. On the director set `library` and `animated_sprite_path`.
4. From your controller, call `director.request(&"walk")` each frame for ambient animation, and
   `director.set_context(&"grounded")` when the situation changes. The director decides what plays.

Runnable examples of the director, the context machine, and the action queue live in the project's
source repository (`templates/`); they are not part of this addon package.

## The character (actor)

The context machine and actions drive a duck-typed "actor": any object exposing a small surface
(`get_velocity` / `set_velocity` / `is_on_floor` / `get_facing` / `set_facing`). You don't need a base
class. For a 2D character you can extend the shipped `FlowCharacterBody2D`: a `CharacterBody2D` that
already implements that surface (native velocity/floor + facing, with an optional `sprite` flipped to
match facing), so you only write your movement/behaviour. See `FlowActor` for the full contract.

## The tag vocabulary (recommended)

Tags coordinate the modules by convention, so a typo silently breaks things. To avoid that:

1. Create a `FlowTagSet` resource and list your tags (`grounded`, `airborne`, …).
2. Point `Project Settings → Flow → Tag Set` at it.

Now every tag field across the modules (`FlowContextState.tag`, `FlowTransition.to_tag`,
`context_tags`, …) becomes a **dropdown** of your vocabulary, while still letting you type a new tag.
`FlowContextMachine` also surfaces editor warnings for unknown/duplicate tags and broken transitions.

## Transition conditions

A transition fires when its `FlowCondition` returns true. Conditions are **polled every machine tick**
(they are not signals or events): each frame the machine calls `condition.evaluate(actor)` and switches
state on the first transition whose guard is true. There are three kinds:

- `FlowMethodCondition` (no code, set in the Inspector or the Studio panel): fires when a no-argument
  boolean method on the actor returns true, for example `is_on_floor`. Tick `negate` to invert. This
  covers most physics/state checks.
- `FlowCallableCondition` (code): evaluates a `Callable` that receives the actor and returns a bool.
  Callables are not Inspector-serializable, so build it in code. Use it for composite or comparison
  guards:

```gdscript
var t := FlowTransition.new()
t.to_tag = &"falling"
t.condition = FlowCallableCondition.create(func(actor): return actor.velocity.y > 0.0)
```

- A custom `FlowCondition` subclass (code): for a reusable guard with its own exported parameters:

```gdscript
@tool
extends FlowCondition
class_name SpeedAboveCondition
@export var threshold := 200.0
func evaluate(actor: Object) -> bool:
	return absf(actor.velocity.x) >= threshold
```

The Studio panel edits `FlowMethodCondition` directly (the no-code case) and shows the other two as
"custom (code)"; edit those in the Inspector or in code.

## License

MIT. See [LICENSE](LICENSE). Free to use in commercial and non-commercial projects.


