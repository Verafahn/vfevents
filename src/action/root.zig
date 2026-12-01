const action_map = @import("ActionMap.zig");
const input = @import("Input.zig");
const processor = @import("Processor.zig");

/// Creates an action map: a set of named intents and their callbacks.
pub const ActionMap = action_map.ActionMap;
/// An event processor that drives a set of action maps.
pub const Processor = processor.Processor;
/// A type-erased reference to an action map.
pub const MapRef = processor.Processor.MapRef;
/// The accumulated input state of one frame.
pub const Input = input.Input;
pub const WindowState = input.WindowState;
pub const KeyboardState = input.KeyboardState;
pub const MouseState = input.MouseState;
pub const GamepadState = input.GamepadState;
pub const GamepadInput = input.GamepadInput;

test {
    _ = @import("tests.zig");
}
