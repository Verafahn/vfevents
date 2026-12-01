# Backends

Backends are optional modules. Each backend instance produces one event source
through `backend.eventSource()`, and backends never own the native window. The
application creates and destroys the native window; the backend attaches to it
and restores native state on `deinit`.

## GLFW backend

Module: `vfevents_glfw`. Build option: `-Dglfw=true` (enabled by default when
`vfevents` is the root project).

```zig
const glfw_backend = @import("vfevents_glfw");
const glfw = glfw_backend.glfw;
```

The module re-exports the translated GLFW binding used by the backend, so the
application can create the window without adding another binding. Translation
defines `GLFW_INCLUDE_NONE`; the backend does not need an OpenGL context and
works with window hints such as `GLFW_NO_API`.

Lifecycle:

```zig
var backend: glfw_backend.Backend = undefined;
backend.init(.{ .glfw_window = window });
defer backend.deinit();
```

The caller must call `glfwInit` and `glfwCreateWindow` before `init`, and must
keep the window alive until `deinit`. The backend replaces the window's GLFW
callbacks and user pointer, and restores them in `deinit`. Do not set custom
GLFW callbacks or a user pointer while the backend is attached.

Event pumping:

- Polling the event source calls `glfwPollEvents` and samples gamepads.
- Callback-only applications should call `backend.pump()` from their loop.
- `glfwPollEvents` also dispatches the backend's GLFW callbacks, so calling it
  directly delivers callback events; call `backend.pump()` to additionally
  sample gamepad state.

Gamepads:

- A gamepad is reported only when GLFW maps it (`glfwGetGamepadState`
  succeeds). Raw joysticks that are not recognized as standard gamepads are
  ignored.
- Connection, button, and axis events are synthesized by sampling at each
  pump. Axis events are emitted whenever the sampled value changes.
- `max_gamepads` matches GLFW's joystick slot count.

`close_requested` is reported as an event. The GLFW backend does not set the
window's should-close flag; the application decides whether to close or
destroy the window.

## Windows API backend

Module: `vfevents_windows`. Build option: `-Dwindows=true`, only valid for
Windows targets. Enabled by default on Windows when `vfevents` is the root
project.

The backend delivers window, keyboard, and mouse event kinds through the
event source. It has no gamepad events.

Lifecycle:

```zig
var backend: windows_backend.Backend = undefined;
backend.init(.{ .hwnd = hwnd });
defer backend.deinit();
```

The caller creates the `HWND` and keeps it alive until `deinit`. The backend
subclasses the window procedure, stores itself in a private window property,
and restores the previous procedure and removes the property in `deinit`. Use
one backend per window.

Event pumping:

- Polling the event source drains pending window messages with `PeekMessage`,
  `TranslateMessage`, and `DispatchMessage`.
- Callback-only applications can keep their own `GetMessage`/`DispatchMessage`
  loop; the subclassed window procedure invokes listeners as messages arrive.
- `backend.pump()` is available when an application needs to drain messages
  explicitly.

Behavior:

- `WM_CLOSE` is reported as `close_requested` and is not forwarded to the
  previous window procedure. The application decides whether to destroy the
  window.
- `WM_CHAR` text input combines UTF-16 surrogate pairs into one code point.
- `WM_SIZE` drives `resized`, `framebuffer_resized`, `iconified`, `restored`,
  and `maximized`. `restored` is emitted only when leaving a minimized or
  maximized state.
- `WM_DPICHANGED` drives `content_scale_changed`.
- `WM_MOVE` drives `moved`; `WM_PAINT` drives `refreshed`.
- Mouse enter tracking starts at the first mouse move; `left` comes from
  `WM_MOUSELEAVE`.
- Horizontal and vertical wheel deltas are normalized to one unit per notch.

## Cross-backend consistency

The event types expose normalized values, not native identifiers:

- Keys use the shared `Key` enum; backend scan codes and virtual-key codes are
  not exposed.
- Mouse and gamepad buttons use the shared enums.
- Window sizes are reported in screen coordinates and framebuffer sizes in
  pixels.
- Scroll deltas use positive-up/positive-right units. GLFW can report
  fractional offsets; the Windows API reports wheel notches.
- Modifiers are derived from the state the native API reports for the event.
- Events may be delivered to both the polling queue and the listener.

Application code that uses only the event types does not change when switching
between the GLFW and Windows backends, apart from backend construction and
window ownership.
