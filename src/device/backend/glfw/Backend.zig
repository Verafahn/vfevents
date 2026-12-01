const std = @import("std");
const glfw = @import("glfw");
const vfevents = @import("vfevents");

const convert = @import("convert.zig");

const EventQueue = vfevents.EventQueue;
const Gamepad = vfevents.Gamepad;
const Keyborad = vfevents.Keyboard;
const Mouse = vfevents.Mouse;
const Window = vfevents.Window;

const gamepad_button_count = @typeInfo(Gamepad.Button).@"enum".field_names.len;
const gamepad_axis_count = @typeInfo(Gamepad.Axis).@"enum".field_names.len;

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
/// One backend instance serves the window, keyboard, mouse, and gamepad
/// interfaces of one GLFW window. The caller owns GLFW and the window; the
/// backend only borrows the window and takes over its callbacks and user
/// pointer until `deinit`.
pub const Backend = struct {
    const Self = @This();

    const GamepadState = struct {
        connected: bool = false,
        buttons: std.EnumSet(Gamepad.Button) = .empty,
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

    window_queue: EventQueue(Window.Event, 128) = .{},
    keyboard_queue: EventQueue(Keyborad.Event, 256) = .{},
    mouse_queue: EventQueue(Mouse.Event, 256) = .{},
    gamepad_queue: EventQueue(Gamepad.Event, 512) = .{},

    window_listener: ?Window.Listener = null,
    keyboard_listener: ?Keyborad.Listener = null,
    mouse_listener: ?Mouse.Listener = null,
    gamepad_listener: ?Gamepad.Listener = null,

    gamepads: [Gamepad.max_devices]GamepadState = @splat(.{}),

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

        self.* = undefined;
    }

    /// Processes pending GLFW events and samples gamepads.
    ///
    /// Polling any interface calls this automatically. Applications that only
    /// use listeners may call it explicitly from their event loop.
    pub fn pump(self: *Self) void {
        glfw.glfwPollEvents();
        self.updateGamepads();
    }

    /// Returns the window event interface.
    pub inline fn window(self: *Self) Window {
        return .{ .vptr = self, .vtable = &window_vtable };
    }

    /// Returns the keyboard event interface.
    pub inline fn keyboard(self: *Self) Keyborad {
        return .{ .vptr = self, .vtable = &keyboard_vtable };
    }

    /// Returns the mouse event interface.
    pub inline fn mouse(self: *Self) Mouse {
        return .{ .vptr = self, .vtable = &mouse_vtable };
    }

    /// Returns the gamepad event interface.
    pub inline fn gamepad(self: *Self) Gamepad {
        return .{ .vptr = self, .vtable = &gamepad_vtable };
    }

    fn emitWindow(self: *Self, event: Window.Event) void {
        self.window_queue.push(event);
        if (self.window_listener) |listener| listener.callback(listener.context, event);
    }

    fn emitKeyboard(self: *Self, event: Keyborad.Event) void {
        self.keyboard_queue.push(event);
        if (self.keyboard_listener) |listener| listener.callback(listener.context, event);
    }

    fn emitMouse(self: *Self, event: Mouse.Event) void {
        self.mouse_queue.push(event);
        if (self.mouse_listener) |listener| listener.callback(listener.context, event);
    }

    fn emitGamepad(self: *Self, event: Gamepad.Event) void {
        self.gamepad_queue.push(event);
        if (self.gamepad_listener) |listener| listener.callback(listener.context, event);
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
                    self.emitGamepad(.{ .disconnected = id });
                }
                continue;
            }

            if (!previous.connected) {
                previous.* = .{ .connected = true };
                self.emitGamepad(.{ .connected = id });
            }

            for (0..gamepad_button_count) |index| {
                const button = std.enums.fromInt(Gamepad.Button, index) orelse continue;
                const down = state.buttons[index] != 0;
                if (down == previous.buttons.contains(button)) continue;
                if (down) {
                    previous.buttons.insert(button);
                } else {
                    previous.buttons.remove(button);
                }
                self.emitGamepad(.{ .button = .{
                    .id = id,
                    .button = button,
                    .state = if (down) .press else .release,
                } });
            }

            for (0..gamepad_axis_count) |index| {
                const axis = std.enums.fromInt(Gamepad.Axis, index) orelse continue;
                const value = state.axes[index];
                if (value == previous.axes[index]) continue;
                previous.axes[index] = value;
                self.emitGamepad(.{ .axis = .{
                    .id = id,
                    .axis = axis,
                    .value = value,
                } });
            }
        }
    }

    fn pollWindow(vptr: *anyopaque, out: *Window.Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.pump();
        out.* = self.window_queue.pop() orelse return false;
        return true;
    }

    fn listenWindow(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?Window.Handler,
        ret_addr: usize,
    ) void {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.window_listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
    }

    fn pollKeyboard(vptr: *anyopaque, out: *Keyborad.Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.pump();
        out.* = self.keyboard_queue.pop() orelse return false;
        return true;
    }

    fn listenKeyboard(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?Keyborad.Handler,
        ret_addr: usize,
    ) void {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.keyboard_listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
    }

    fn pollMouse(vptr: *anyopaque, out: *Mouse.Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.pump();
        out.* = self.mouse_queue.pop() orelse return false;
        return true;
    }

    fn listenMouse(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?Mouse.Handler,
        ret_addr: usize,
    ) void {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.mouse_listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
    }

    fn pollGamepad(vptr: *anyopaque, out: *Gamepad.Event, ret_addr: usize) bool {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.pump();
        out.* = self.gamepad_queue.pop() orelse return false;
        return true;
    }

    fn listenGamepad(
        vptr: *anyopaque,
        context: ?*anyopaque,
        handler: ?Gamepad.Handler,
        ret_addr: usize,
    ) void {
        _ = ret_addr;
        const self: *Self = @ptrCast(@alignCast(vptr));
        self.gamepad_listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
    }

    fn fromWindow(handle: ?*glfw.GLFWwindow) ?*Self {
        const pointer = glfw.glfwGetWindowUserPointer(handle) orelse return null;
        return @ptrCast(@alignCast(pointer));
    }

    fn windowPosCallback(handle: ?*glfw.GLFWwindow, x: c_int, y: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.{ .moved = .{ .x = x, .y = y } });
    }

    fn windowSizeCallback(handle: ?*glfw.GLFWwindow, width: c_int, height: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.{ .resized = .{
            .width = convert.window.size(width),
            .height = convert.window.size(height),
        } });
    }

    fn windowCloseCallback(handle: ?*glfw.GLFWwindow) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.close_requested);
    }

    fn windowRefreshCallback(handle: ?*glfw.GLFWwindow) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.refreshed);
    }

    fn windowFocusCallback(handle: ?*glfw.GLFWwindow, focused: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(if (focused != 0) .focus_gained else .focus_lost);
    }

    fn windowIconifyCallback(handle: ?*glfw.GLFWwindow, iconified: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(if (iconified != 0) .iconified else .restored);
    }

    fn windowMaximizeCallback(handle: ?*glfw.GLFWwindow, maximized: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(if (maximized != 0) .maximized else .restored);
    }

    fn framebufferSizeCallback(handle: ?*glfw.GLFWwindow, width: c_int, height: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.{ .framebuffer_resized = .{
            .width = convert.window.size(width),
            .height = convert.window.size(height),
        } });
    }

    fn windowContentScaleCallback(
        handle: ?*glfw.GLFWwindow,
        x_scale: f32,
        y_scale: f32,
    ) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitWindow(.{ .content_scale_changed = .{
            .x_scale = x_scale,
            .y_scale = y_scale,
        } });
    }

    fn cursorPosCallback(handle: ?*glfw.GLFWwindow, x: f64, y: f64) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitMouse(.{ .moved = .{ .x = x, .y = y } });
    }

    fn cursorEnterCallback(handle: ?*glfw.GLFWwindow, entered: c_int) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitMouse(if (entered != 0) .entered else .left);
    }

    fn mouseButtonCallback(
        handle: ?*glfw.GLFWwindow,
        button: c_int,
        action: c_int,
        mods: c_int,
    ) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        const value = convert.mouse_button.fromGlfw(button) orelse return;
        self.emitMouse(.{ .button = .{
            .button = value,
            .state = convert.key.stateFromGlfw(action),
            .modifiers = convert.modifiers.fromGlfw(mods),
        } });
    }

    fn scrollCallback(handle: ?*glfw.GLFWwindow, x_offset: f64, y_offset: f64) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        self.emitMouse(.{ .scrolled = .{ .x_offset = x_offset, .y_offset = y_offset } });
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
        self.emitKeyboard(.{ .key = .{
            .key = convert.key.fromGlfw(key),
            .state = convert.key.stateFromGlfw(action),
            .modifiers = convert.modifiers.fromGlfw(mods),
        } });
    }

    fn charCallback(handle: ?*glfw.GLFWwindow, codepoint: c_uint) callconv(.c) void {
        const self = fromWindow(handle) orelse return;
        if (codepoint > 0x10ffff) return;
        if (codepoint < 32 or (codepoint > 126 and codepoint < 160)) return;
        self.emitKeyboard(.{ .text = .{ .codepoint = @intCast(codepoint) } });
    }
};

const window_vtable: Window.VTable = .{
    .poll = Backend.pollWindow,
    .listen = Backend.listenWindow,
};

const keyboard_vtable: Keyborad.VTable = .{
    .poll = Backend.pollKeyboard,
    .listen = Backend.listenKeyboard,
};

const mouse_vtable: Mouse.VTable = .{
    .poll = Backend.pollMouse,
    .listen = Backend.listenMouse,
};

const gamepad_vtable: Gamepad.VTable = .{
    .poll = Backend.pollGamepad,
    .listen = Backend.listenGamepad,
};

test {
    std.testing.refAllDecls(@This());
}
