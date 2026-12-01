/// A button-like input transition.
pub const ButtonState = enum {
    /// The button or key was pressed.
    press,
    /// The button or key was released.
    release,
    /// The key produced an auto-repeat while held.
    repeat,
};
