const std = @import("std");
const glfw = @import("glfw");
const vfevents = @import("vfevents");

const convert = @import("convert.zig");

const log = std.log.scoped(.@"vfevents:glfw");

const Event = vfevents.Event;
const EventQueue = vfevents.EventQueue;
const EventSource = vfevents.EventSource;
const GamepadAxis = vfevents.GamepadAxis;
const GamepadButton = vfevents.GamepadButton;

const gamepad_button_count = @typeInfo(GamepadButton).@"enum".field_names.len;
const gamepad_axis_count = @typeInfo(GamepadAxis).@"enum".field_names.len;

comptime {
    if (gamepad_button_count != @as(usize, @intCast(glfw.GLFW_GAMEPAD_BUTTON_LAST + 1))) {
        @compileError("gamepad button count does not match GLFW");
    }
    if (gamepad_axis_count != @as(usize, @intCast(glfw.GLFW_GAMEPAD_AXIS_LAST + 1))) {
        @compileError("gamepad axis count does not match GLFW");
    }
}

/// A GLFW event backend.
///
/// One backend instance serves one event source for one GLFW window. The
/// caller owns GLFW and the window; the backend only borrows the window and
/// takes over its callbacks and user pointer until `deinit`.
pub const Backend = struct {
    const Self = @This();

    const GamepadState = struct {
        connected: bool = false,
        buttons: std.EnumSet(GamepadButton) = .empty,
        axes: [gamepad_axis_count]f32 = @splat(0),
    };

    const PreviousCallbacks = struct {
        window_pos: glfw.GLFWwindowposfun = null,
        window_size: glfw.GLFWwindowsizefun = null,
        window_close: glfw.GLFWwindowclosefun = null,
        window_refresh: glfw.GLFWwindowrefreshfun = null,
        window_focus: glfw.GLFWwindowfocusfun = null,
        window_iconify: glfw.GLFWwindowiconifyfun = null,
        window_maximize: glfw.GLFWwindowmaximizefun = null,
        framebuffer_size: glfw.GLFWframebuffersizefun = null,
        window_content_scale: glfw.GLFWwindowcontentscalefun = null,
        cursor_pos: glfw.GLFWcursorposfun = null,
        cursor_enter: glfw.GLFWcursorenterfun = null,
        mouse_button: glfw.GLFWmousebuttonfun = null,
        scroll: glfw.GLFWscrollfun = null,
        key: glfw.GLFWkeyfun = null,
        char: glfw.GLFWcharfun = null,
    };

    pub const Options = struct {
        /// The window whose events are delivered.
        glfw_window: *glfw.GLFWwindow,
    };

    glfw_window: *glfw.GLFWwindow,
    previous_user_pointer: ?*anyopaque = null,
    previous_callbacks: PreviousCallbacks = .{},

    event_queue: EventQueue(Event, 1024) = .{},
    listener: ?EventSource.Listener = null,

    gamepads: [vfevents.max_gamepads]GamepadState = @splat(.{}),

    /// Attaches the backend to a GLFW window.
    ///
    /// # Note
    /// `glfwInit` must have been called and the window must have been created
    /// by the caller. The backend replaces the window's callbacks and user
    /// pointer until `deinit`; it does not own or destroy the window.
    pub fn init(self: *Self, options: Options) void {
        const glfw_window = options.glfw_window;
        const previous_user_pointer = glfw.glfwGetWindowUserPointer(glfw_window);

        self.* = .{
            .glfw_window = glfw_window,
            .previous_user_pointer = previous_user_pointer,
            .previous_callbacks = .{
                .window_pos = glfw.glfwSetWindowPosCallback(glfw_window, windowPosCallback),
                .window_size = glfw.glfwSetWindowSizeCallback(glfw_window, windowSizeCallback),
                .window_close = glfw.glfwSetWindowCloseCallback(glfw_window, windowCloseCallback),
                .window_refresh = glfw.glfwSetWindowRefreshCallback(glfw_window, windowRefreshCallback),
                .window_focus = glfw.glfwSetWindowFocusCallback(glfw_window, windowFocusCallback),
                .window_iconify = glfw.glfwSetWindowIconifyCallback(glfw_window, windowIconifyCallback),
                .window_maximize = glfw.glfwSetWindowMaximizeCallback(glfw_window, windowMaximizeCallback),
                .framebuffer_size = glfw.glfwSetFramebufferSizeCallback(glfw_window, framebufferSizeCallback),
                .window_content_scale = glfw.glfwSetWindowContentScaleCallback(glfw_window, windowContentScaleCallback),
                .cursor_pos = glfw.glfwSetCursorPosCallback(glfw_window, cursorPosCallback),
                .cursor_enter = glfw.glfwSetCursorEnterCallback(glfw_window, cursorEnterCallback),
                .mouse_button = glfw.glfwSetMouseButtonCallback(glfw_window, mouseButtonCallback),
                .scroll = glfw.glfwSetScrollCallback(glfw_window, scrollCallback),
                .key = glfw.glfwSetKeyCallback(glfw_window, keyCallback),
                .char = glfw.glfwSetCharCallback(glfw_window, charCallback),
            },
        };
        glfw.glfwSetWindowUserPointer(glfw_window, self);
        log.debug("attached backend to GLFW window 0x{x}", .{@intFromPtr(glfw_window)});
    }

    /// Detaches the backend and restores the window's previous callbacks and
    /// user pointer.
    pub fn deinit(self: *Self) void {
        const glfw_window = self.glfw_window;
        if (glfw.glfwGetWindowUserPointer(glfw_window) == @as(?*anyopaque, self)) {
            glfw.glfwSetWindowUserPointer(glfw_window, self.previous_user_pointer);
        }

        _ = glfw.glfwSetWindowPosCallback(glfw_window, self.previous_callbacks.window_pos);
        _ = glfw.glfwSetWindowSizeCallback(glfw_window, self.previous_callbacks.window_size);
        _ = glfw.glfwSetWindowCloseCallback(glfw_window, self.previous_callbacks.window_close);
        _ = glfw.glfwSetWindowRefreshCallback(glfw_window, self.previous_callbacks.window_refresh);
        _ = glfw.glfwSetWindowFocusCallback(glfw_window, self.previous_callbacks.window_focus);
        _ = glfw.glfwSetWindowIconifyCallback(glfw_window, self.previous_callbacks.window_iconify);
        _ = glfw.glfwSetWindowMaximizeCallback(glfw_window, self.previous_callbacks.window_maximize);
        _ = glfw.glfwSetFramebufferSizeCallback(glfw_window, self.previous_callbacks.framebuffer_size);
        _ = glfw.glfwSetWindowContentScaleCallback(glfw_window, self.previous_callbacks.window_content_scale);
        _ = glfw.glfwSetCursorPosCallback(glfw_window, self.previous_callbacks.cursor_pos);
        _ = glfw.glfwSetCursorEnterCallback(glfw_window, self.previous_callbacks.cursor_enter);
        _ = glfw.glfwSetMouseButtonCallback(glfw_window, self.previous_callbacks.mouse_button);
        _ = glfw.glfwSetScrollCallback(glfw_window, self.previous_callbacks.scroll);
        _ = glfw.glfwSetKeyCallback(glfw_window, self.previous_callbacks.key);
        _ = glfw.glfwSetCharCallback(glfw_window, self.previous_callbacks.char);

        log.debug("detached backend from GLFW window 0x{x}", .{@intFromPtr(glfw_window)});
        self.* = undefined;
    }

    /// Processes pending GLFW events and samples gamepads.
    ///
    /// Polling the event source calls this automatically. Applications that
    /// only use listeners may call it explicitly from their event loop.
    pub fn pump(self: *Self) void {
        glfw.glfwPollEvents();
        self.updateGamepads();
    }

    /// Returns the event source.
    pub inline fn eventSource(self: *Self) EventSource {
        return .{ .vptr = self, .vtable = &vtable };
    }

    fn emit(self: *Self, event: Event) void {
        self.event_queue.push(event);
        if (self.listener) |listener| listener.callback(listener.context, event);
    }

    fn updateGamepads(self: *Self) void {
        var joystick: c_int = 0;
        while (joystick <= glfw.GLFW_JOYSTICK_LAST) : (joystick += 1) {
            const id: u8 = @intCast(joystick);
            var state: glfw.GLFWgamepadstate = undefined;
            const present = glfw.glfwGetGamepadState(joystick, &state) != 0;
            const previous = &self.gamepads[id];

            if (!present) {
                if (previous.connected) {
                    previous.* = .{};
                    log.info("gamepad {d} disconnected", .{id});
                    self.emit(.{ .gamepad = .{ .disconnected = id } });
                }
                continue;
            }

            if (!previous.connected) {
                previous.* = .{ .connected = true };
                log.info("gamepad {d} connected", .{id});
                self.emit(.{ .gamepad = .{ .connected = id } });
            }

            for (0..gamepad_button_count) |index| {
                const button = std.enums.fromInt(GamepadButton, index) orelse continue;
                const down = state.buttons[index] != 0;
                if (down == previous.buttons.contains(button)) continue;
                if (down) {
                    previous.buttons.insert(button);
                } else {
                    previous.buttons.remove(button);
                }
                self.emit(.{ .gamepad = .{ .button = .{
                    .id = id,
                    .button = button,
                    .state = if (down) .press else .release,
                } } });
            }

            for (0..gamepad_axis_count) |index| {
                const axis = std.enums.fromInt(GamepadAxis, index) orelse continue;
                const value = state.axes[index];
                if (value == previous.axes[index]) continue;
                previous.axes[index] = value;
                self.emit(.{ .gamepad = .{ .axis = .{
                    .id = id,
                    .axis = axis,
                    .value = value,
                } } });
            }
        }
    }

    fn poll(vptr: *anyopaque, out: *Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.pump();
        out.* = self.event_queue.pop() orelse return false;
        return true;
    }

    fn listen(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?EventSource.Handler,
        ret_addr: usize,
    ) void {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
    }

    fn fromWindow(handle: ?*glfw.GLFWwindow) ?*Self {
        const window = handle orelse return null;
        const pointer = glfw.glfwGetWindowUserPointer(window) orelse {
            log.warn("GLFW callback for window 0x{x} has no vfevents backend attached", .{@intFromPtr(window)});
            return null;
        };
        return @ptrCast(@alignCast(pointer));
    }

    fn windowPosCallback(handle: ?*glfw.GLFWwindow, x: c_int, y: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .{ .moved = .{ .x = x, .y = y } } });
    }

    fn windowSizeCallback(handle: ?*glfw.GLFWwindow, width: c_int, height: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .{ .resized = .{
            .width = convert.window.size(width),
            .height = convert.window.size(height),
        } } });
    }

    fn windowCloseCallback(handle: ?*glfw.GLFWwindow) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .close_requested });
    }

    fn windowRefreshCallback(handle: ?*glfw.GLFWwindow) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .refreshed });
    }

    fn windowFocusCallback(handle: ?*glfw.GLFWwindow, focused: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = if (focused != 0) .focus_gained else .focus_lost });
    }

    fn windowIconifyCallback(handle: ?*glfw.GLFWwindow, iconified: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = if (iconified != 0) .iconified else .restored });
    }

    fn windowMaximizeCallback(handle: ?*glfw.GLFWwindow, maximized: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = if (maximized != 0) .maximized else .restored });
    }

    fn framebufferSizeCallback(handle: ?*glfw.GLFWwindow, width: c_int, height: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .{ .framebuffer_resized = .{
            .width = convert.window.size(width),
            .height = convert.window.size(height),
        } } });
    }

    fn windowContentScaleCallback(
        handle: ?*glfw.GLFWwindow,
        x_scale: f32,
        y_scale: f32,
    ) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .window = .{ .content_scale_changed = .{
            .x_scale = x_scale,
            .y_scale = y_scale,
        } } });
    }

    fn cursorPosCallback(handle: ?*glfw.GLFWwindow, x: f64, y: f64) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .mouse = .{ .moved = .{ .x = x, .y = y } } });
    }

    fn cursorEnterCallback(handle: ?*glfw.GLFWwindow, entered: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .mouse = if (entered != 0) .entered else .left });
    }

    fn mouseButtonCallback(
        handle: ?*glfw.GLFWwindow,
        button: c_int,
        action: c_int,
        mods: c_int,
    ) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        const value = convert.mouse_button.fromGlfw(button) orelse return;
        self.emit(.{ .mouse = .{ .button = .{
            .button = value,
            .state = convert.key.stateFromGlfw(action),
            .modifiers = convert.modifiers.fromGlfw(mods),
        } } });
    }

    fn scrollCallback(handle: ?*glfw.GLFWwindow, x_offset: f64, y_offset: f64) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .mouse = .{ .scrolled = .{ .x_offset = x_offset, .y_offset = y_offset } } });
    }

    fn keyCallback(
        handle: ?*glfw.GLFWwindow,
        key: c_int,
        scancode: c_int,
        action: c_int,
        mods: c_int,
    ) callconv(.c) void {
        _ = scancode;
        const self = fromWindow(handle) orelse return;
        self.emit(.{ .keyboard = .{ .key = .{
            .key = convert.key.fromGlfw(key),
            .state = convert.key.stateFromGlfw(action),
            .modifiers = convert.modifiers.fromGlfw(mods),
        } } });
    }

    fn charCallback(handle: ?*glfw.GLFWwindow, codepoint: c_uint) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        if (codepoint > 0x10ffff) return;
        if (codepoint < 32 or (codepoint > 126 and codepoint < 160)) return;
        self.emit(.{ .keyboard = .{ .text = .{ .codepoint = @intCast(codepoint) } } });
    }
};

const vtable: EventSource.VTable = .{
    .poll = Backend.poll,
    .listen = Backend.listen,
};

test {
    std.testing.refAllDecls(@This());
}
