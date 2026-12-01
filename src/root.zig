const action = @import("action/root.zig");
const button_state = @import("device/ButtonState.zig");
const event_queue = @import("device/backend/EventQueue.zig");
const gamepad_interface = @import("device/Gamepad.zig");
const key_type = @import("device/Key.zig");
const keyborad_interface = @import("device/Keyborad.zig");
const modifiers_type = @import("device/Modifiers.zig");
const mouse_interface = @import("device/Mouse.zig");
const window_interface = @import("device/Window.zig");

/// A type-erased window event source.
pub const Window = window_interface;
/// A type-erased keyboard event source.
pub const Keyboard = keyborad_interface;
/// A type-erased mouse event source.
pub const Mouse = mouse_interface;
/// A type-erased gamepad event source.
pub const Gamepad = gamepad_interface;

/// A keyboard key.
pub const Key = key_type.Key;
/// The modifier keys held while an input event was produced.
pub const Modifiers = modifiers_type.Modifiers;
/// A button-like input transition.
pub const ButtonState = button_state.ButtonState;
/// A fixed-capacity FIFO event queue for backend implementations.
pub const EventQueue = event_queue.EventQueue;

/// Creates an action map: a set of named intents and their callbacks.
pub const ActionMap = action.ActionMap;
/// An event processor that drives a set of action maps.
pub const Processor = action.Processor;
/// A type-erased reference to an action map.
pub const MapRef = action.MapRef;
/// The accumulated input state of one frame.
pub const Input = action.Input;
pub const WindowState = action.WindowState;
pub const KeyboardState = action.KeyboardState;
pub const MouseState = action.MouseState;
pub const GamepadState = action.GamepadState;
pub const GamepadInput = action.GamepadInput;
