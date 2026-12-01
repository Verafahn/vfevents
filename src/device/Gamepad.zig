const button_state = @import("ButtonState.zig");

const Self = @This();

/// The maximum number of simultaneously connected gamepads.
pub const max_devices = 16;

/// A type-erased gamepad event source.
///
/// The referenced backend is not owned by this interface and must outlive it.
vptr: *anyopaque,
vtable: *const VTable,

pub const ButtonState = button_state.ButtonState;

/// A standard-layout gamepad button.
pub const Button = enum(u8) {
    a,
    b,
    x,
    y,
    left_bumper,
    right_bumper,
    back,
    start,
    guide,
    left_thumb,
    right_thumb,
    dpad_up,
    dpad_right,
    dpad_down,
    dpad_left,
};

/// A standard-layout gamepad axis.
pub const Axis = enum(u8) {
    left_x,
    left_y,
    right_x,
    right_y,
    left_trigger,
    right_trigger,
};

pub const VTable = struct {
    /// Polls one pending event without blocking.
    poll: *const fn (vptr: *anyopaque, out: *Event, ret_addr: usize) bool,
    /// Installs or removes the event listener.
    listen: *const fn (vptr: *anyopaque, context: ?*anyopaque, handler: ?Handler, ret_addr: usize) void,
};

/// Receives gamepad events while a listener is installed.
pub const Handler = *const fn (context: ?*anyopaque, event: Event) void;

/// A bound gamepad event handler.
pub const Listener = struct {
    context: ?*anyopaque = null,
    callback: Handler,
};

/// A gamepad event.
pub const Event = union(enum) {
    /// A gamepad was connected. The payload is its device index.
    connected: u8,
    /// A gamepad was disconnected. The payload is its device index.
    disconnected: u8,
    /// A button was pressed or released.
    button: struct {
        id: u8,
        button: Button,
        state: ButtonState,
    },
    /// An axis value changed.
    axis: struct {
        id: u8,
        axis: Axis,
        value: f32,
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
