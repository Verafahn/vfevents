# Interface model

The four public interfaces (`Window`, `Keyboard`, `Mouse`, and `Gamepad`) are
two-word, type-erased values: `vptr` points at a backend instance and `vtable`
points at a static table of two functions. Interfaces do not own the backend
and never import backend-specific types. One backend instance can produce all
four interfaces.

## Vtable functions

Each interface has exactly two virtual functions:

```zig
poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
```

`poll` writes at most one pending event and returns whether an event was
written. `listen` installs a handler, or removes it when `handler` is `null`.

Every virtual function receives a trailing `ret_addr` parameter. It exists so
that forwarding interfaces can preserve their caller's return address. Use
`@returnAddress()` to obtain it; Zig 0.17.1 has no `@returnAddr` builtin.

## Function families

Each vtable function has four public forms. Taking the window `poll` function
as an example:

| Role | Name | Return address |
| --- | --- | --- |
| Raw vtable wrapper | `rawPoll` | explicit `ret_addr` |
| Raw wrapper | `poll` | implicit `@returnAddress()` |
| Convenience wrapper | `pollEvent` | implicit `@returnAddress()` |
| Convenience wrapper | `pollEventWithAddr` | explicit `ret_addr` |

The `listen` function follows the same pattern:

| Role | Name | Return address |
| --- | --- | --- |
| Raw vtable wrapper | `rawListen` | explicit `ret_addr` |
| Raw wrapper | `listen` | implicit `@returnAddress()` |
| Convenience wrapper | `setListener` | implicit `@returnAddress()` |
| Convenience wrapper | `setListenerWithAddr` | explicit `ret_addr` |

All forms without an explicit `ret_addr` delegate to the form with one. The raw
forms mirror the vtable signature. The convenience forms remove the error-prone
output pointer (`pollEvent` returns `?Event`) and the two loose listener fields
(`setListener` takes a `Listener` value).

## Delivery modes

Polling and callbacks are independent delivery channels:

- `pollEvent` never blocks. Call it until it returns `null`.
- `setListener` installs a callback that the backend invokes synchronously
  while it processes input. Remove it with `setListener(null)`.

A backend may deliver an event to both channels. Applications should normally
consume each event through one channel only. The action layer uses polling.

Callbacks run on the thread that drives the backend. The GLFW backend invokes
callbacks from `glfwPollEvents`; the Windows backend invokes them from the
window procedure. A listener must not poll or pump its own backend.

## Events

### Window

| Event | Payload |
| --- | --- |
| `close_requested` | none |
| `focus_gained`, `focus_lost` | none |
| `iconified`, `restored`, `maximized` | none |
| `moved` | `x: i32`, `y: i32` |
| `resized` | `width: u32`, `height: u32` in screen coordinates |
| `framebuffer_resized` | `width: u32`, `height: u32` in pixels |
| `content_scale_changed` | `x_scale: f32`, `y_scale: f32` |
| `refreshed` | none |

`close_requested` reports the request only. The backend does not close or
destroy the window.

### Keyboard

| Event | Payload |
| --- | --- |
| `key` | `key: Key`, `state: ButtonState`, `modifiers: Modifiers` |
| `text` | `codepoint: u21` |

Control code points (below 32, or between 127 and 159) are not reported as
text.

`ButtonState` is `press`, `release`, or `repeat`. `Key` covers the standard
physical keys; use enum tags rather than numeric values. `Modifiers` contains
`shift`, `control`, `alt`, `super`, `caps_lock`, and `num_lock`.

### Mouse

| Event | Payload |
| --- | --- |
| `moved` | `x: f64`, `y: f64` in screen coordinates |
| `button` | `button: Button`, `state: ButtonState`, `modifiers: Modifiers` |
| `scrolled` | `x_offset: f64`, `y_offset: f64` |
| `entered`, `left` | none |

`Button` is `left`, `right`, `middle`, and `button_4` through `button_8`.

### Gamepad

| Event | Payload |
| --- | --- |
| `connected` | device index `u8` |
| `disconnected` | device index `u8` |
| `button` | `id: u8`, `button: Button`, `state: ButtonState` |
| `axis` | `id: u8`, `axis: Axis`, `value: f32` |

Device indices are below `Gamepad.max_devices` (16). Buttons and axes use the
standard gamepad layout (`a`, `b`, `x`, `y`, bumpers, sticks, d-pad, and the
six standard axes). Axis values are in the range `[-1, 1]` for sticks and
`[0, 1]` for triggers.

## Writing a backend

A backend needs one instance shared by the interfaces it supports. For each
supported interface, provide a `poll` implementation and a `listen`
implementation, place them in a `VTable`, and return
`Interface{ .vptr = self, .vtable = &vtable }` from an accessor.

The optional `vfevents.EventQueue` type is a fixed-capacity FIFO queue that
drops the oldest event when full. It is useful for buffering events that
originate in native callbacks and are consumed by `poll`.

Rules for custom backends:

- Do not import backend-specific types into an interface file.
- Keep polling non-blocking.
- Deliver an event to the installed listener only while the backend is
  processing input, not from a background thread.
- Preserve the semantics described in the event tables above so that
  application code does not change when the backend changes.
