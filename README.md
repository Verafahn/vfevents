# vfevents

`vfevents` provides a backend-agnostic input event interface and a small action
mapping layer for Zig applications. The same application code can poll or
receive window, keyboard, mouse, and gamepad events from different backends
without importing backend-specific types.

## Features

- One event interface for window, keyboard, mouse, and gamepad events, with a
  top-level `union(enum)` distinguishing the device kind.
- Polling and callback delivery with identical semantics across backends.
- Optional GLFW backend for all four event kinds.
- Optional Windows API backend for window, keyboard, and mouse events.
- `ActionMap` and `Processor` for mapping accumulated input to named intents;
  one processor can hold maps with different action enums.
- No dependencies in the interface itself; backends are optional.

## Requirements

- Zig 0.17.1.

## Using the package

Add the package as a dependency and import the public module. Backends are
opt-in through the package's build options.

```zig
// build.zig.zon
.dependencies = .{
    .vfevents = .{ .path = "../vfevents" },
},
```

```zig
// build.zig
const vfevents = b.dependency("vfevents", .{
    .target = target,
    .optimize = optimize,
    .glfw = true, // expose the optional GLFW backend
});

exe.root_module.addImport("vfevents", vfevents.module("vfevents"));
exe.root_module.addImport("vfevents_glfw", vfevents.module("vfevents_glfw"));
```

## Quick example

```zig
const std = @import("std");
const vfevents = @import("vfevents");
const glfw_backend = @import("vfevents_glfw");
const glfw = glfw_backend.glfw;

pub fn main() !void {
    if (glfw.glfwInit() == 0) return error.GlfwInitFailed;
    defer glfw.glfwTerminate();

    glfw.glfwWindowHint(glfw.GLFW_CLIENT_API, glfw.GLFW_NO_API);
    const window = glfw.glfwCreateWindow(800, 600, "vfevents", null, null) orelse
        return error.WindowCreationFailed;
    defer glfw.glfwDestroyWindow(window);

    var backend: glfw_backend.Backend = undefined;
    backend.init(.{ .glfw_window = window });
    defer backend.deinit();

    const events = backend.eventSource();

    var running = true;
    while (running) {
        while (events.pollEvent()) |event| {
            switch (event) {
                .window => |value| {
                    if (value == .close_requested) running = false;
                },
                .keyboard => |value| switch (value) {
                    .key => |key| std.debug.print(
                        "{s} {s}\n",
                        .{ @tagName(key.key), @tagName(key.state) },
                    ),
                    .text => {},
                },
                .mouse => {},
                .gamepad => {},
            }
        }
        _ = glfw.glfwWaitEventsTimeout(1.0 / 60.0);
    }
}
```

The Windows backend follows the same pattern; see the examples and the
documentation.

## Building

```sh
zig build            # configure the package and its optional backends
zig build test       # run unit tests
zig build examples   # run all examples
zig build run-example-action
zig build run-example-glfw-polling
zig build run-example-glfw-callbacks
zig build run-example-windows-polling
```

The GLFW backend is enabled by default when the package is the root project;
the Windows backend defaults to enabled on Windows. Use `-Dglfw=false` or
`-Dwindows=false` to disable them.

## Documentation

- [Interface model](docs/interfaces.md)
- [Action mapping](docs/actions.md)
- [Backends](docs/backends.md)
- [Building and examples](docs/building.md)
