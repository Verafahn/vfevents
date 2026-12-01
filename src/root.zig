const action = @import("action/root.zig");
const button_state = @import("device/ButtonState.zig");
const event = @import("device/Event.zig");
const event_queue = @import("device/backend/EventQueue.zig");
const event_source = @import("device/EventSource.zig");
const gamepad_event = @import("device/GamepadEvent.zig");
const keyboard_event = @import("device/KeyboardEvent.zig");
const key_type = @import("device/Key.zig");
const modifiers_type = @import("device/Modifiers.zig");
const mouse_event = @import("device/MouseEvent.zig");
const window_event = @import("device/WindowEvent.zig");

/// A type-erased input event source for all device events.
pub const EventSource = event_source;
/// An input event from any device.
pub const Event = event.Event;

/// A window event.
pub const WindowEvent = window_event.WindowEvent;
/// A keyboard event.
pub const KeyboardEvent = keyboard_event.KeyboardEvent;
/// A mouse event.
pub const MouseEvent = mouse_event.MouseEvent;
/// A mouse button.
pub const MouseButton = mouse_event.Button;
/// A gamepad event.
pub const GamepadEvent = gamepad_event.GamepadEvent;
/// A standard-layout gamepad button.
pub const GamepadButton = gamepad_event.Button;
/// A standard-layout gamepad axis.
pub const GamepadAxis = gamepad_event.Axis;
/// The maximum number of simultaneously connected gamepads.
pub const max_gamepads = gamepad_event.max_devices;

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
