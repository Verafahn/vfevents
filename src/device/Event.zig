const gamepad_event = @import("GamepadEvent.zig");
const keyboard_event = @import("KeyboardEvent.zig");
const mouse_event = @import("MouseEvent.zig");
const window_event = @import("WindowEvent.zig");

/// An input event from any device.
pub const Event = union(enum) {
    window: window_event.WindowEvent,
    keyboard: keyboard_event.KeyboardEvent,
    mouse: mouse_event.MouseEvent,
    gamepad: gamepad_event.GamepadEvent,
};
