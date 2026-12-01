const std = @import("std");
const vfevents = @import("vfevents");

const convert = @import("convert.zig");
const win32 = @import("win32.zig");

const EventQueue = vfevents.EventQueue;
const Keyborad = vfevents.Keyboard;
const Mouse = vfevents.Mouse;
const Window = vfevents.Window;

/// A Windows API event backend.
///
/// One backend instance serves the window, keyboard, and mouse interfaces of
/// one window. The caller owns the window; the backend subclasses its window
/// procedure until `deinit`.
pub const Backend = struct {
    const Self = @This();

    pub const Options = struct {
        /// The window whose events are delivered.
        hwnd: win32.HWND,
    };

    hwnd: win32.HWND,
    previous_wnd_proc: win32.WNDPROC,

    window_queue: EventQueue(Window.Event, 128) = .{},
    keyboard_queue: EventQueue(Keyborad.Event, 256) = .{},
    mouse_queue: EventQueue(Mouse.Event, 256) = .{},

    window_listener: ?Window.Listener = null,
    keyboard_listener: ?Keyborad.Listener = null,
    mouse_listener: ?Mouse.Listener = null,

    mouse_tracking: bool = false,
    pending_high_surrogate: ?u16 = null,
    iconified: bool = false,
    maximized: bool = false,

    /// Attaches the backend to a window.
    ///
    /// # Note
    /// The window procedure is subclassed. `WM_CLOSE` is reported as an event
    /// and is not forwarded; the application decides whether to destroy the
    /// window. The backend does not own or destroy the window.
    ///
    /// # Panic
    /// The window property or window procedure cannot be installed.
    pub fn init(self: *Self, options: Options) void {
        self.* = .{
            .hwnd = options.hwnd,
            .previous_wnd_proc = undefined,
        };

        if (win32.setProp(self.hwnd, win32.backend_property, self) == 0) {
            self.* = undefined;
            @panic("vfevents: SetPropW failed");
        }

        const previous = win32.setWindowProc(self.hwnd, wndProc);
        if (previous == 0) {
            _ = win32.removeProp(self.hwnd, win32.backend_property);
            self.* = undefined;
            @panic("vfevents: SetWindowLongPtrW failed");
        }
        self.previous_wnd_proc = @ptrFromInt(@as(usize, @bitCast(previous)));
    }

    /// Detaches the backend and restores the previous window procedure.
    pub fn deinit(self: *Self) void {
        _ = win32.setWindowProc(self.hwnd, self.previous_wnd_proc);
        _ = win32.removeProp(self.hwnd, win32.backend_property);
        self.* = undefined;
    }

    /// Dispatches all pending messages for the window.
    ///
    /// Polling any interface calls this automatically. Applications that only
    /// use listeners may call it explicitly from their message loop.
    pub fn pump(self: *Self) void {
        var message: win32.MSG = undefined;
        while (win32.peekMessage(&message, self.hwnd, 0, 0, win32.pm_remove) != 0) {
            _ = win32.translateMessage(&message);
            _ = win32.dispatchMessage(&message);
        }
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

    fn wndProc(
        hwnd: win32.HWND,
        message: win32.UINT,
        wparam: win32.WPARAM,
        lparam: win32.LPARAM,
    ) callconv(.winapi) win32.LRESULT {
        const pointer = win32.getProp(hwnd, win32.backend_property) orelse
            return win32.defWindowProc(hwnd, message, wparam, lparam);
        const self: *Self = @ptrCast(@alignCast(pointer));

        if (message == win32.wm_close) {
            self.emitWindow(.close_requested);
            return 0;
        }

        self.handleMessage(message, wparam, lparam);
        return win32.callWindowProc(self.previous_wnd_proc, hwnd, message, wparam, lparam);
    }

    fn handleMessage(
        self: *Self,
        message: win32.UINT,
        wparam: win32.WPARAM,
        lparam: win32.LPARAM,
    ) void {
        const lparam_bits: usize = @bitCast(lparam);
        switch (message) {
            win32.wm_setfocus => self.emitWindow(.focus_gained),
            win32.wm_killfocus => self.emitWindow(.focus_lost),
            win32.wm_move => self.emitWindow(.{ .moved = .{
                .x = win32.word.signedLow(lparam_bits),
                .y = win32.word.signedHigh(lparam_bits),
            } }),
            win32.wm_size => self.handleSize(wparam, lparam_bits),
            win32.wm_paint => self.emitWindow(.refreshed),
            win32.wm_keydown, win32.wm_syskeydown, win32.wm_keyup, win32.wm_syskeyup => {
                self.handleKey(message, wparam, lparam_bits);
            },
            win32.wm_char => self.handleChar(wparam),
            win32.wm_mousemove => self.handleMouseMove(lparam_bits),
            win32.wm_mouseleave => {
                self.mouse_tracking = false;
                self.emitMouse(.left);
            },
            win32.wm_lbuttondown => self.emitMouseButton(.left, .press),
            win32.wm_lbuttonup => self.emitMouseButton(.left, .release),
            win32.wm_rbuttondown => self.emitMouseButton(.right, .press),
            win32.wm_rbuttonup => self.emitMouseButton(.right, .release),
            win32.wm_mbuttondown => self.emitMouseButton(.middle, .press),
            win32.wm_mbuttonup => self.emitMouseButton(.middle, .release),
            win32.wm_xbuttondown, win32.wm_xbuttonup => self.handleXButton(message, wparam),
            win32.wm_mousewheel => {
                const delta: f64 = @floatFromInt(@as(i16, @bitCast(win32.word.high(wparam))));
                self.emitMouse(.{ .scrolled = .{
                    .x_offset = 0,
                    .y_offset = delta / win32.wheel_delta,
                } });
            },
            win32.wm_mousehwheel => {
                const delta: f64 = @floatFromInt(@as(i16, @bitCast(win32.word.high(wparam))));
                self.emitMouse(.{ .scrolled = .{
                    .x_offset = delta / win32.wheel_delta,
                    .y_offset = 0,
                } });
            },
            win32.wm_dpichanged => {
                const x_scale = @as(f32, @floatFromInt(win32.word.low(wparam))) / 96.0;
                const y_scale = @as(f32, @floatFromInt(win32.word.high(wparam))) / 96.0;
                self.emitWindow(.{ .content_scale_changed = .{
                    .x_scale = x_scale,
                    .y_scale = y_scale,
                } });
            },
            else => {},
        }
    }

    fn handleSize(self: *Self, wparam: win32.WPARAM, lparam: usize) void {
        const width = win32.word.low(lparam);
        const height = win32.word.high(lparam);
        switch (wparam) {
            win32.size_minimized => {
                if (!self.iconified) {
                    self.iconified = true;
                    self.maximized = false;
                    self.emitWindow(.iconified);
                }
            },
            win32.size_maximized => {
                if (!self.maximized) {
                    self.maximized = true;
                    self.iconified = false;
                    self.emitWindow(.maximized);
                }
                self.emitResize(width, height);
            },
            win32.size_restored => {
                const was_iconified = self.iconified;
                const was_maximized = self.maximized;
                self.iconified = false;
                self.maximized = false;
                if (was_iconified or was_maximized) self.emitWindow(.restored);
                self.emitResize(width, height);
            },
            else => {},
        }
    }

    fn emitResize(self: *Self, width: u16, height: u16) void {
        self.emitWindow(.{ .resized = .{ .width = width, .height = height } });
        self.emitWindow(.{ .framebuffer_resized = .{ .width = width, .height = height } });
    }

    fn handleKey(self: *Self, message: win32.UINT, wparam: win32.WPARAM, lparam: usize) void {
        const state: Keyborad.ButtonState = switch (message) {
            win32.wm_keyup, win32.wm_syskeyup => .release,
            else => if ((lparam & (@as(usize, 1) << 30)) != 0) .repeat else .press,
        };
        self.emitKeyboard(.{ .key = .{
            .key = convert.key.fromVirtualKey(@truncate(wparam)),
            .state = state,
            .modifiers = convert.modifiers.current(),
        } });
    }

    fn handleChar(self: *Self, wparam: win32.WPARAM) void {
        const value: u16 = @truncate(wparam);
        if (value >= 0xd800 and value <= 0xdbff) {
            self.pending_high_surrogate = value;
            return;
        }
        if (value >= 0xdc00 and value <= 0xdfff) {
            const high = self.pending_high_surrogate orelse return;
            self.pending_high_surrogate = null;
            const codepoint: u21 = @intCast(0x10000 +
                ((@as(u32, high) - 0xd800) << 10) +
                (@as(u32, value) - 0xdc00));
            if (isTextCodepoint(codepoint)) {
                self.emitKeyboard(.{ .text = .{ .codepoint = codepoint } });
            }
            return;
        }
        self.pending_high_surrogate = null;
        const codepoint: u21 = @intCast(value);
        if (isTextCodepoint(codepoint)) {
            self.emitKeyboard(.{ .text = .{ .codepoint = codepoint } });
        }
    }

    fn isTextCodepoint(codepoint: u21) bool {
        return codepoint >= 32 and (codepoint <= 126 or codepoint >= 160);
    }

    fn handleMouseMove(self: *Self, lparam: usize) void {
        if (!self.mouse_tracking) {
            var tracking: win32.TRACKMOUSEEVENT = .{
                .dwFlags = win32.tme_leave,
                .hwndTrack = self.hwnd,
            };
            if (win32.trackMouseEvent(&tracking) != 0) {
                self.mouse_tracking = true;
                self.emitMouse(.entered);
            }
        }
        self.emitMouse(.{ .moved = .{
            .x = @floatFromInt(win32.word.signedLow(lparam)),
            .y = @floatFromInt(win32.word.signedHigh(lparam)),
        } });
    }

    fn emitMouseButton(self: *Self, button: Mouse.Button, state: Mouse.ButtonState) void {
        self.emitMouse(.{ .button = .{
            .button = button,
            .state = state,
            .modifiers = convert.modifiers.current(),
        } });
    }

    fn handleXButton(self: *Self, message: win32.UINT, wparam: win32.WPARAM) void {
        const button: Mouse.Button = switch (win32.word.high(wparam)) {
            win32.xbutton1 => .button_4,
            win32.xbutton2 => .button_5,
            else => return,
        };
        const state: Mouse.ButtonState = if (message == win32.wm_xbuttondown) .press else .release;
        self.emitMouseButton(button, state);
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

test {
    std.testing.refAllDecls(@This());
}
