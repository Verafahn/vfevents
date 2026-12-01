const button_state = @import("ButtonState.zig");

/// The maximum number of simultaneously connected gamepads.
pub const max_devices = 16;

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

/// A gamepad event.
pub const GamepadEvent = union(enum) {
    /// A gamepad was connected. The payload is its device index.
    connected: u8,
    /// A gamepad was disconnected. The payload is its device index.
    disconnected: u8,
    /// A button was pressed or released.
    button: struct {
        id: u8,
        button: Button,
        state: button_state.ButtonState,
    },
    /// An axis value changed.
    axis: struct {
        id: u8,
        axis: Axis,
        value: f32,
    },
};
