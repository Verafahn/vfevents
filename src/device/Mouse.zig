const button_state = @import("ButtonState.zig");
const modifiers_type = @import("Modifiers.zig");

const Self = @This();

/// A type-erased mouse event source.
///
/// The referenced backend is not owned by this interface and must outlive it.
vptr: *anyopaque,
vtable: *const VTable,

pub const ButtonState = button_state.ButtonState;
pub const Modifiers = modifiers_type.Modifiers;

/// A mouse button.
pub const Button = enum(u8) {
    left,
    right,
    middle,
    button_4,
    button_5,
    button_6,
    button_7,
    button_8,
};

pub const VTable = struct {
    /// Polls one pending event without blocking.
    poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
    /// Installs or removes the event listener.
    listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
};

/// Receives mouse events while a listener is installed.
pub const Handler = *const fn (context: ?*anyopaque, event: Event) void;

/// A bound mouse event handler.
pub const Listener = struct {
    context: ?*anyopaque = null,
    callback: Handler,
};

/// A mouse event.
pub const Event = union(enum) {
    /// The cursor moved.
    moved: struct {
        x: f64,
        y: f64,
    },
    /// A button was pressed or released.
    button: struct {
        button: Button,
        state: ButtonState,
        modifiers: Modifiers,
    },
    /// The scroll wheel or a touchpad gesture scrolled.
    scrolled: struct {
        x_offset: f64,
        y_offset: f64,
    },
    /// The cursor entered the window.
    entered,
    /// The cursor left the window.
    left,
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
