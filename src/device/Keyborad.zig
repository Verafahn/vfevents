const button_state = @import("ButtonState.zig");
const key_type = @import("Key.zig");
const modifiers_type = @import("Modifiers.zig");

const Self = @This();

/// A type-erased keyboard event source.
///
/// The referenced backend is not owned by this interface and must outlive it.
vptr: *anyopaque,
vtable: *const VTable,

pub const ButtonState = button_state.ButtonState;
pub const Key = key_type.Key;
pub const Modifiers = modifiers_type.Modifiers;

pub const VTable = struct {
    /// Polls one pending event without blocking.
    poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
    /// Installs or removes the event listener.
    listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
};

/// Receives keyboard events while a listener is installed.
pub const Handler = *const fn (context: ?*anyopaque, event: Event) void;

/// A bound keyboard event handler.
pub const Listener = struct {
    context: ?*anyopaque = null,
    callback: Handler,
};

/// A keyboard event.
pub const Event = union(enum) {
    /// A key was pressed, released, or repeated.
    key: struct {
        key: Key,
        state: ButtonState,
        modifiers: Modifiers,
    },
    /// A Unicode code point was produced as text input.
    text: struct {
        codepoint: u21,
    },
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
