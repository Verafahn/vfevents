const std = @import("std");

const event_type = @import("Event.zig");

const Self = @This();

/// A type-erased input event source.
///
/// The referenced backend is not owned by this interface and must outlive it.
/// One source delivers window, keyboard, mouse, and gamepad events.
vptr: *anyopaque,
vtable: *const VTable,

/// An input event from any device.
pub const Event = event_type.Event;

pub const VTable = struct {
    /// Polls one pending event without blocking.
    poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
    /// Installs or removes the event listener.
    listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
};

/// Receives input events while a listener is installed.
pub const Handler = *const fn (context: ?*anyopaque, event: Event) void;

/// A bound input event handler.
pub const Listener = struct {
    context: ?*anyopaque = null,
    callback: Handler,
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
        event: Event = .{ .window = .close_requested },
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

    const event = interface.pollEvent().?;
    try std.testing.expect(event == .window);
    try std.testing.expect(mock.last_ret_addr != 0);
    try std.testing.expect(interface.pollEvent() == null);

    mock.delivered = false;
    const with_addr = interface.pollEventWithAddr(0x1234).?;
    try std.testing.expect(with_addr == .window);
    try std.testing.expectEqual(@as(usize, 0x1234), mock.last_ret_addr);

    const callbacks = struct {
        fn handle(context: ?*anyopaque, value: Event) void {
            _ = context;
            _ = value;
        }
    };

    interface.setListener(.{ .context = &mock, .callback = callbacks.handle });
    try std.testing.expect(mock.listener != null);
    try std.testing.expectEqual(@as(?*anyopaque, &mock), mock.listener.?.context);

    interface.setListener(null);
    try std.testing.expect(mock.listener == null);
}
