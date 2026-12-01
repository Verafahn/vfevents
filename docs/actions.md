# Action mapping

The action layer turns accumulated input into named intents. It has three
pieces:

- `Action`: an application-defined enum whose values are intents such as
  `jump` or `move_left`.
- `ActionMap(Action)`: a set of registered actions of one action enum type,
  with trigger and activation callbacks.
- `Processor`: a set of maps with exactly one active map at a time. It polls
  event interfaces and evaluates the active map.

`ActionMap` is generic over its action enum, but `Processor` is not. Maps with
different action enum types can be attached to the same processor.

## Defining maps

```zig
const std = @import("std");
const vfevents = @import("vfevents");

const GameAction = enum { move_left, move_right, jump };
const MenuAction = enum { resume_game, quit };

const GameMap = vfevents.ActionMap(GameAction);
const MenuMap = vfevents.ActionMap(MenuAction);
const Processor = vfevents.Processor;
```

An action map stores one entry per action. `register` adds an entry or replaces
its callbacks without changing its position in registration order.
`unregister` removes the entry.

```zig
var game_map = GameMap.init(allocator);
defer game_map.deinit();

try game_map.register(.{
    .action = .jump,
    .when = whenJump,
    .then = thenJump,
    .context = null,
});
```

`when` and `then` have the same signature shape:

```zig
fn whenJump(context: ?*anyopaque, processor: *Processor) bool;
fn thenJump(context: ?*anyopaque, processor: *Processor) void;
```

The `context` is the pointer passed to `register`; it is not interpreted by the
action layer. The `processor` gives the callback access to the current input
and action state.

## Trigger evaluation

`Processor.process` performs these steps:

1. Clear transient input state (`pressed`, `released`, `scroll`, and similar).
2. Drain every enabled interface with `pollEvent` and update `Input`.
3. If a map is active, evaluate each registered `when` callback once, in
   registration order. A non-`null` return marks the action active for this
   frame.
4. Commit the new action states.
5. Call each `then` callback whose action changed from inactive to active, in
   registration order.

`when` is therefore a frame predicate, not an event filter. Use the input state
to express event combinations:

```zig
fn whenDash(context: ?*anyopaque, processor: *Processor) bool {
    _ = context;
    const input = processor.input();
    return input.keyboard.isDown(.left_shift) and
        input.keyboard.wasPressed(.d);
}
```

An action without a `when` callback never becomes active automatically.
Replacing a registration replaces both callbacks and the context.

## Input state

`processor.input()` returns the accumulated state of the last frame.

| Group | Members |
| --- | --- |
| `window` | `focused`, `iconified`, `maximized`, `width`, `height`, `framebuffer_width`, `framebuffer_height`, `x`, `y`, `x_scale`, `y_scale`, `close_requested`, and transient change flags |
| `keyboard` | `down`, `pressed`, `released`, `repeated`, `modifiers`, with `isDown`, `wasPressed`, `wasReleased`, `wasRepeated` |
| `mouse` | `down`, `pressed`, `released`, `modifiers`, `x`, `y`, `scroll_x`, `scroll_y`, `inside`, `entered`, `left`, with button query helpers |
| `gamepad` | `devices[id]`, each with `connected`, `down`, `pressed`, `released`, axes, and query helpers |

Gamepad device indices are below `Gamepad.max_devices`. `close_requested` is
latched until the application resets it; other change flags are cleared by
`beginFrame` at the start of each `process`.

## Processor lifecycle and map selection

```zig
var processor = Processor.init(allocator);
defer processor.deinit();

try processor.attach(game_map.asMapRef(), "game");
try processor.attach(menu_map.asMapRef(), "menu");

processor.select("game");
processor.process(.{
    .window = backend.window(),
    .keyboard = backend.keyboard(),
    .mouse = backend.mouse(),
    .gamepad = backend.gamepad(),
});

if (processor.actionOf(GameAction, .jump)) {
    // Execute the intent of the active game map.
}

processor.select("menu");
processor.process(.{});
if (processor.actionOf(MenuAction, .resume_game)) {
    // Execute the intent of the active menu map.
}
```

Map names are strings. The processor copies the name; the map itself is
borrowed and must outlive the processor's use of it. `attach` takes a
`MapRef` produced by `ActionMap.asMapRef` and replaces an attachment with the
same name. `detach` removes it. `selectNone` deactivates the current map.

Selecting a map resets both the previous and the new map's action states. Only
the active map is evaluated, so action names are resolved against the active
map's enum. This makes it valid for different maps to use different enums, or
even the same tag name with different meanings.

`activeMap` returns a type-erased `MapRef`. Custom map implementations can
provide one through `asMapRef` and attach it with `attach`.

## Querying actions

`processor.action` takes an action tag name:

```zig
processor.action("jump");
```

`processor.actionOf` takes an enum type and value and forwards the tag name:

```zig
processor.actionOf(GameAction, .jump);
```

The lookup is by tag name in the active map. It returns `false` when no map is
active, the active map has no action with that name, or the action is inactive.

## Notes

- `process` consumes events through polling. Do not also consume the same
  interfaces through listeners unless duplicated delivery is acceptable.
- `process` enables only the interfaces passed in `Sources`; `null` fields are
  skipped.
- Activation callbacks may query the processor, but must not attach, detach,
  select, register, or unregister maps while the map is being evaluated.
- An action map should not be attached to more than one processor while its
  state is in use, and attaching the same map under multiple names shares its
  state.
