# Flow Machine - Technical Manual (English)

Complete reference for the free Flow Machine runtime. For a short overview see the
[README](../README.md). Spanish version: [`manual_es.md`](manual_es.md).

## Contents

1. [Overview](#overview)
2. [Installation and project settings](#installation-and-project-settings)
3. [Core concepts](#core-concepts)
4. [Animation director](#animation-director)
5. [Context machine](#context-machine)
6. [Actions and combos](#actions-and-combos)
7. [Full character recipe](#full-character-recipe)
8. [Tips and pitfalls](#tips-and-pitfalls)

## Overview

Flow Machine is one addon with four decoupled modules:

- **core**: shared base (`FlowLog`, `FlowActor`, `FlowCharacterBody2D`, `FlowTagSet`).
- **director**: `FlowAnimationDirector`, a priority and context arbiter for animation requests.
- **context**: `FlowContextMachine`, a tag-based state machine.
- **actions**: `FlowAction` and `FlowActionQueue`, discrete moves and a combo queue.

The modules never reference each other. They coordinate only through `StringName` **context tags**, so
you can use one module alone or all three together. Data lives in Resources you edit in the Inspector;
you write code only for custom behaviour (a state's movement, an action's effect).

## Installation and project settings

1. Copy `addons/flow_machine/` into your project.
2. Enable **Flow Machine** in `Project > Project Settings > Plugins`.

Enabling the plugin declares two optional project settings:

- `flow/tag_set` (String, file path): points at your project `FlowTagSet` resource. Powers the tag
  dropdowns across every Flow field.
- `flow/debug_enabled` (bool, default `false`): turns `FlowLog` output on. Off by default so a shipped
  game stays silent.

## Core concepts

### Context tags

A context tag is a `StringName` such as `&"grounded"` or `&"airborne"`. It is the single vocabulary the
three modules share: the machine's current tag, the animation entries' valid contexts, and the actions'
allowed contexts all use the same names. Nothing enforces the vocabulary at runtime, so a typo silently
breaks coordination. Use a `FlowTagSet` to avoid that.

### FlowTagSet (project vocabulary)

`FlowTagSet` is a Resource holding `tags: Array[StringName]`. Create one, list your tags, and point the
`flow/tag_set` project setting at it. Every tag field in Flow then becomes a dropdown of that list while
still letting you type a new tag. `FlowContextMachine` also emits editor warnings for tags that are not
in the set.

Useful API:

- `has_tag(tag) -> bool`
- `FlowTagSet.get_project_tag_set() -> FlowTagSet` (static, loads the one named by the project setting).

### The actor contract (FlowActor)

The context machine and actions operate on a duck-typed "actor". Any object exposing the methods below
works, so you do not have to extend a base class:

- `get_velocity() -> Vector2`, `set_velocity(v: Vector2)`
- `is_on_floor() -> bool`
- `get_facing() -> int` (1 = right, -1 = left), `set_facing(dir: int)`

A `CharacterBody2D` already provides `get_velocity` / `set_velocity` / `is_on_floor` natively, so only
facing is custom. `FlowActor` (a RefCounted) documents the contract and can be used as an optional base.

### FlowCharacterBody2D (ready-made actor)

`FlowCharacterBody2D` extends `CharacterBody2D` and implements the full actor surface for you: native
velocity and floor plus `get_facing` / `set_facing` / `flip_facing`, backed by `_facing`. Assign its
optional `sprite: AnimatedSprite2D` to have it flipped automatically to match facing. Extend it for your
player or enemy, then write only movement and behaviour.

### FlowLog

`FlowLog` is an opt-in static logger. Flow code never prints unless `flow/debug_enabled` is true. In your
own code you can call `FlowLog.from(get_script(), "message")` or toggle it at runtime with
`FlowLog.set_enabled(true)`.

## Animation director

### FlowAnimationDirector (Node)

Many sources may request an animation each frame. The director decides what actually plays, based on
each animation's priority and the current context tag.

Properties:

- `library: FlowAnimationLibrary`: the animations it knows about.
- `animated_sprite_path: NodePath`: an `AnimatedSprite2D` to drive with the shipped backend.
- `interchangeable_priority_threshold: int` (default 2): equal-priority requests at or below this value
  swap fluidly instead of being rejected.

Arbitration, when a request arrives:

1. If the animation is not in the library, it is rejected.
2. If the animation is not valid in the current context, it is ignored silently.
3. If nothing is playing, it plays.
4. If the request has higher priority than what plays, it interrupts.
5. If equal priority and at or below the threshold, it swaps fluidly (idle to walk, for example).
6. Otherwise it is rejected (priority lock).

Key methods:

- `request(animation_name, requester = null)`: ask to play an animation. The optional requester is any
  object; if it has `on_animation_interrupted()` it is notified on interruption.
- `set_context(tag)`: update the active context tag (usually driven by a context machine).
- `stop()`, `current_animation()`, `is_playing()`, `current_context()`.
- `set_backend(backend)`: drive something other than an `AnimatedSprite2D` (see Backends).

Signals: `animation_started(name)`, `animation_finished(name)`, `animation_rejected(name, reason)`,
`animation_interrupted(previous, next)`.

### FlowAnimationLibrary and FlowAnimationEntry

`FlowAnimationLibrary` holds `entries: Array[FlowAnimationEntry]` and offers `get_by_name(name)` and
`has(name)` (cached by name). If you mutate `entries` from code without triggering the resource's
`changed` signal, call `invalidate()` to refresh the lookup.

`FlowAnimationEntry`:

- `name: StringName`: must match an animation the backend can play (a `SpriteFrames` animation name).
- `priority: int`: higher interrupts lower.
- `context_tags: Array[StringName]`: contexts this animation is valid in. Empty means valid everywhere.

### Backends

The director only decides which animation should play; playing it is delegated to a
`FlowAnimationBackend`. The shipped `FlowAnimatedSprite2DBackend` drives an `AnimatedSprite2D` and
forwards its natural completion as the backend's `finished` signal. To drive an `AnimationPlayer` or
anything else, subclass `FlowAnimationBackend` (implement `play`, `stop`, `has`, emit `finished` when a
non-looping animation ends) and call `director.set_backend(your_backend)` in code.

## Context machine

### FlowContextMachine (Node)

A tag-driven state machine. Each tick it evaluates transitions (the any-state list first, then the
current state's list) and switches on the first guard that holds, then updates the active state.

Properties:

- `states: Array[FlowContextState]`: the states it manages. Each needs a unique `tag`.
- `any_state_transitions: Array[FlowTransition]`: evaluated every tick regardless of the active state,
  before the state's own transitions. This is the "decide the state from physics each frame" pattern as
  an ordered, priority-like list (first match wins).
- `initial_tag: StringName`: the state to start in (defaults to the first state).
- `actor_path: NodePath`: the node passed to states and conditions as the actor. Empty means the
  machine's parent.
- `director_path: NodePath`: an optional node with `set_context(tag)` (a `FlowAnimationDirector`) kept in
  sync on every state change. Wire this so animations follow context.
- `tick_mode`: `PHYSICS` (default), `IDLE`, or `MANUAL` (you call `update(delta)` yourself).
- `auto_start: bool` (default true): start on ready. Set false when you configure states from code, then
  call `start()`.

Key methods: `start()`, `update(delta)`, `change_state(tag)`, `current_tag()`, `current_state()`,
`is_in(tag)`, `has_started()`. Signals: `state_entered(tag)`, `state_exited(tag)`,
`state_changed(from, to)`.

Editor validation: `_get_configuration_warnings()` flags empty or duplicate tags, transitions to unknown
tags, an initial tag that is not among the states, and tags not in the project `FlowTagSet`.

### FlowContextState (Resource, subclass it)

A state is one context. Subclass `FlowContextState` and override the lifecycle:

- `enter()`: called when the state becomes active.
- `exit()`: called when it stops being active.
- `update(delta)`: called every tick while active. This is where you read input, apply velocity through
  the actor, and request the state's ambient animation.

Configure `tag` and `transitions` in the Inspector. Reach the character with `actor()` and the machine
with `machine()`. A state instance belongs to one machine (it may hold per-state working vars), so do
not share a single state resource between two machines.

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
    # request "walk" or "idle" through your director here
```

### FlowTransition and conditions

`FlowTransition` has `to_tag: StringName` and `condition: FlowCondition`. It fires when the condition
returns true. A null condition never fires. Conditions are polled every tick (not signals or events).

Three condition kinds:

- `FlowMethodCondition` (no code): calls a no-argument boolean method on the actor, for example
  `is_on_floor`. Tick `negate` to invert. Covers most physics and state checks.
- `FlowCallableCondition` (code): evaluates a `Callable(actor) -> bool`. Build it in code with
  `FlowCallableCondition.create(func(actor): return actor.velocity.y > 0.0)`. Useful for closures.
- A custom `FlowCondition` subclass (code): override `evaluate(actor) -> bool` for a reusable guard with
  its own exported parameters.

## Actions and combos

### FlowAction (Resource, subclass it)

A discrete move (a kick, a flip, an attack). Properties:

- `id: StringName`: enqueue and look up by this.
- `animation: StringName`: the animation it requests. Should be non-looping (see Pitfalls).
- `context_tags: Array[StringName]`: contexts it may run in. Empty means any context.
- `horizontal_impulse`, `vertical_impulse`: optional default impulse (facing-aware on X).

Override the lifecycle hooks for logic: `on_start()`, `on_end()`, `on_interrupted()`, `on_rejected(reason)`.
The queue drives these from the director's animation signals, so an action's physics stay in sync with
its animation. Reach the character with `actor()`.

Impulse helpers:

- `apply_default_impulse()`: applies `horizontal_impulse` / `vertical_impulse`.
- `apply_impulse(h, v, facing_aware = true, blend = 0.5)`: X eases toward the facing-aware target by
  `blend` (0 keeps current X, 1 snaps), Y is set directly.
- `get_simulated_impulse(facing)`: the resulting impulse without touching the actor (for previews).

### FlowActionRegistry (Resource)

Holds `actions: Array[FlowAction]` and offers `get_by_id(id)` and `has(id)` (cached by id). Call
`invalidate()` if you mutate `actions` from code without emitting `changed`.

### FlowActionQueue (Node)

Runs queued actions one at a time, gated by context and driven by animation.

Properties:

- `registry: FlowActionRegistry`: actions enqueuable by id.
- `director_path: NodePath`: optional `FlowAnimationDirector` that plays the action animations.
- `context_machine_path: NodePath`: optional `FlowContextMachine` used to gate actions by context.
- `actor_path: NodePath`: the actor injected into actions (empty means the queue's parent).
- `auto_update: bool` (default true): process the queue each frame.

Key methods:

- `enqueue(action)`, `enqueue_by_id(id)`: add to the queue.
- `clear()`: empty the pending queue (does not stop the running action).
- `abort_current()`: force-finish the running action (treated as interrupted) and free the queue. Use it
  to cancel a move or to recover from a looping action.
- `update()`, `is_executing()`, `is_empty()`, `size()`, `current_action()`.

Signals: `action_started(id)`, `action_finished(id)`, `action_rejected(id, reason)`, `queue_emptied`.

Degraded modes: with no director, actions run instantly (`on_start` then `on_end`). With no context
machine, every action is runnable in any context.

## Full character recipe

Node layout for a platformer character:

```
Player (FlowCharacterBody2D)   # or a CharacterBody2D implementing the actor surface
├── Sprite (AnimatedSprite2D)
├── Collision (CollisionShape2D)
├── Director (FlowAnimationDirector)   library set, animated_sprite_path -> ../Sprite
├── ContextMachine (FlowContextMachine)  states set, director_path -> ../Director
└── ActionQueue (FlowActionQueue)        registry set, director_path -> ../Director,
                                          context_machine_path -> ../ContextMachine
```

Wiring the NodePaths between the Flow nodes is what makes context-driven animation and action gating
work. In code, the typical controller is thin:

```gdscript
extends FlowCharacterBody2D

@export var machine: FlowContextMachine

func _ready() -> void:
    machine.start()

func _physics_process(delta: float) -> void:
    machine.update(delta)   # the active state applies velocity
    move_and_slide()        # then we move
```

The states own movement and which ambient animation to request; the queue handles special moves.

## Tips and pitfalls

- **Wire the NodePaths.** An empty `director_path` on the machine means animations ignore context. The
  paid Studio panel has an Auto-wire helper; by hand, set them in the Inspector.
- **Action animations must be non-looping.** The queue ends an action on the director's natural-finish
  signal, which a looping animation never emits. Use a non-looping animation, or call `abort_current()`.
- **Do not share a state resource between two machines.** States can hold per-state working vars.
- **Configure from code? Set `auto_start = false`.** Build `states` first, then call `machine.start()`.
- **Prevent tag typos.** Create a `FlowTagSet` and point `flow/tag_set` at it so tag fields become
  dropdowns and the machine warns about unknown tags.
- **Native methods on CharacterBody2D.** `get_velocity` / `set_velocity` / `is_on_floor` are native. Do
  not override them; only facing is custom.
