const std = @import("std");
const vfevents = @import("vfevents");
const glfw_backend = @import("vfevents_glfw");

const glfw = glfw_backend.glfw;

const State = struct {
    close_requested: bool = false,
};

fn onEvent(context: ?*anyopaque, event: vfevents.Event) void {
    const state: *State = @ptrCast(@alignCast(context.?));
    switch (event) {
        .window => |value| {
            if (value == .close_requested) state.close_requested = true;
            std.debug.print("window: {s}\n", .{@tagName(value)});
        },
        .keyboard => |value| switch (value) {
            .key => |key| std.debug.print(
                "keyboard: {s} {s}\n",
                .{ @tagName(key.key), @tagName(key.state) },
            ),
            .text => |text| std.debug.print("text: U+{X}\n", .{text.codepoint}),
        },
        .mouse => |value| std.debug.print("mouse: {s}\n", .{@tagName(value)}),
        .gamepad => |value| std.debug.print("gamepad: {s}\n", .{@tagName(value)}),
    }
}

pub fn main() !void {
    if (glfw.glfwInit() == 0) return error.GlfwInitFailed;
    defer glfw.glfwTerminate();

    glfw.glfwWindowHint(glfw.GLFW_CLIENT_API, glfw.GLFW_NO_API);
    const window = glfw.glfwCreateWindow(960, 540, "vfevents: GLFW callbacks", null, null) orelse
        return error.WindowCreationFailed;
    defer glfw.glfwDestroyWindow(window);

    var backend: glfw_backend.Backend = undefined;
    backend.init(.{ .glfw_window = window });
    defer backend.deinit();

    var state: State = .{};
    backend.eventSource().setListener(.{ .context = &state, .callback = onEvent });

    var frame: usize = 0;
    while (frame < 180 and !state.close_requested) : (frame += 1) {
        backend.pump();
        _ = glfw.glfwWaitEventsTimeout(1.0 / 60.0);
    }

    std.debug.print("finished after {d} frames\n", .{frame});
}
