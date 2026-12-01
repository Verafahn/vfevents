const std = @import("std");

const Self = @This();

/// A type-erased window event source.
///
/// The referenced backend is not owned by this interface and must outlive it.
vptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    /// Polls one pending event without blocking.
    poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
    /// Installs or removes the event listener.
    listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
};

/// Receives window events while a listener is installed.
pub const Handler = *const fn (context: ?*anyopaque, event: Event) void;

/// A bound window event handler.
pub const Listener = struct {
    context: ?*anyopaque = null,
    callback: Handler,
};

/// A window event.
pub const Event = union(enum) {
    /// The user or the window manager requested that the window close.
    close_requested,
    /// The window gained keyboard focus.
    focus_gained,
    /// The window lost keyboard focus.
    focus_lost,
    /// The window was minimized.
    iconified,
    /// The window returned to its normal state.
    restored,
    /// The window was maximized.
    maximized,
    /// The content area moved.
    moved: struct {
        x: i32,
        y: i32,
    },
    /// The content area changed size, in screen coordinates.
    resized: struct {
        width: u32,
        height: u32,
    },
    /// The framebuffer changed size, in pixels.
    framebuffer_resized: struct {
        width: u32,
        height: u32,
    },
    /// The content scale changed.
    content_scale_changed: struct {
        x_scale: f32,
        y_scale: f32,
    },
    /// The window content should be redrawn.
    refreshed,
};

/// Calls `vtable.poll` without an implicit return address.
pub inline fn rawPoll(self: Self, out: *Event, ret_addr: usize) bool {
    return self.vtable.poll(self.vptr, out, ret_addr);
}

/// Calls `vtable.poll` with the caller's return address.
pub inline fn poll(self: Self, out: *Event) bool {
    return self.rawPoll(out, @returnAddress());
}

/// Polls one pending event without blocking.
///
/// # Return
/// The next event, or `null` when no event is pending.
pub inline fn pollEventWithAddr(self: Self, ret_addr: usize) ?Event {
    var event: Event = undefined;
    return if (self.rawPoll(&event, ret_addr)) event else null;
}

/// Polls one pending event without blocking.
///
/// # Return
/// The next event, or `null` when no event is pending.
pub inline fn pollEvent(self: Self) ?Event {
    return self.pollEventWithAddr(@returnAddress());
}

/// Calls `vtable.listen` without an implicit return address.
pub inline fn rawListen(
    self: Self,
    context: ?*anyopaque,
    handler: ?Handler,
    ret_addr: usize,
) void {
    self.vtable.listen(self.vptr, context, handler, ret_addr);
}

/// Calls `vtable.listen` with the caller's return address.
pub inline fn listen(self: Self, context: ?*anyopaque, handler: ?Handler) void {
    self.rawListen(context, handler, @returnAddress());
}

/// Installs or removes the event listener.
///
/// # Arguments
/// - `listener`: the handler to install, or `null` to remove the current one.
pub inline fn setListenerWithAddr(self: Self, listener: ?Listener, ret_addr: usize) void {
    if (listener) |value| {
        self.rawListen(value.context, value.callback, ret_addr);
    } else {
        self.rawListen(null, null, ret_addr);
    }
}

/// Installs or removes the event listener.
///
/// # Arguments
/// - `listener`: the handler to install, or `null` to remove the current one.
pub inline fn setListener(self: Self, listener: ?Listener) void {
    self.setListenerWithAddr(listener, @returnAddress());
}

test "polling wrappers forward events and return addresses" {
    const Mock = struct {
        event: Event = .close_requested,
        delivered: bool = false,
        last_ret_addr: usize = 0,
        listener: ?Listener = null,

        fn interface(self: *@This()) Self {
            return .{ .vptr = self, .vtable = &vtable };
        }

        fn mockPoll(vptr: *anyopaque, out: *Event, ret_addr: usize) bool {
            const self: *@This() = @ptrCast(@alignCast(vptr));
            self.last_ret_addr = ret_addr;
            if (self.delivered) return false;
            self.delivered = true;
            out.* = self.event;
            return true;
        }

        fn mockListen(
            vptr: *anyopaque,
            context: ?*anyopaque,
            handler: ?Handler,
            ret_addr: usize,
        ) void {
            _ = ret_addr;
            const self: *@This() = @ptrCast(@alignCast(vptr));
            self.listener = if (handler) |callback| .{ .context = context, .callback = callback } else null;
        }

        const vtable: VTable = .{ .poll = mockPoll, .listen = mockListen };
    };

    var mock: Mock = .{};
    const interface = mock.interface();

    try std.testing.expect(interface.pollEvent().? == .close_requested);
    try std.testing.expect(mock.last_ret_addr != 0);
    try std.testing.expect(interface.pollEvent() == null);

    mock.delivered = false;
    try std.testing.expect(interface.pollEventWithAddr(0x1234).? == .close_requested);
    try std.testing.expectEqual(@as(usize, 0x1234), mock.last_ret_addr);

    const callbacks = struct {
        fn handle(context: ?*anyopaque, event: Event) void {
            _ = context;
            _ = event;
        }
    };

    interface.setListener(.{ .context = &mock, .callback = callbacks.handle });
    try std.testing.expect(mock.listener != null);
    try std.testing.expectEqual(@as(?*anyopaque, &mock), mock.listener.?.context);

    interface.setListener(null);
    try std.testing.expect(mock.listener == null);
}
