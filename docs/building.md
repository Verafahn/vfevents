# Building and examples

## Modules

The package exposes up to three modules:

| Module | Contents | Availability |
| --- | --- | --- |
| `vfevents` | Event interface, event types, action layer, `EventQueue` | always |
| `vfevents_glfw` | GLFW backend and the GLFW binding | `-Dglfw=true` |
| `vfevents_windows` | Windows API backend | `-Dwindows=true` on Windows |

The core module has no third-party dependencies. Backends are separate so an
application that does not use them does not compile or link them.

## Options

| Option | Default | Meaning |
| --- | --- | --- |
| `-Dglfw` | `true` for the root project, otherwise `false` | Build the GLFW backend |
| `-Dwindows` | `true` for the root project on Windows, otherwise `false` | Build the Windows API backend |

When a downstream project depends on `vfevents`, pass the options through the
dependency:

```zig
const vfevents = b.dependency("vfevents", .{
    .target = target,
    .optimize = optimize,
    .glfw = true,
});
```

The GLFW binding is translated at configure time. The translation dependency is
lazy, so the first configuration may stop after scheduling the fetch and then
configure again automatically.

The Windows backend links `user32`. It can only be built for a Windows target;
requesting it for another target fails during configuration.

## Tests

```sh
zig build test
```

The test step runs the core tests and, when enabled, the backend test modules.
Backend tests compile every backend declaration but do not create native
windows.

## Examples

Each example is an independent package with its own `build.zig` and
`build.zig.zon`. They are not dependencies of `vfevents`; they consume the
repository through a path dependency. Their caches and outputs are local to
their directories.

| Example | Directory | Requirements |
| --- | --- | --- |
| Headless action mapping | `examples/action` | none |
| GLFW polling | `examples/glfw_polling` | GLFW backend |
| GLFW callbacks | `examples/glfw_callbacks` | GLFW backend |
| Windows polling | `examples/windows_polling` | Windows target and Windows backend |

Run one example directly:

```sh
cd examples/action
zig build run
```

From the repository root, the examples are also exposed as build steps. These
steps are only added when `vfevents` is the root project and the required
backend and platform are available.

```sh
zig build examples
zig build run-example-action
zig build run-example-glfw-polling
zig build run-example-glfw-callbacks
zig build run-example-windows-polling
```

Each step runs a nested `zig build run` in the example directory through
`addSystemCommand`, configured with the example directory as its working
directory.
