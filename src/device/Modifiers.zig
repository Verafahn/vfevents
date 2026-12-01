/// The modifier keys held while an input event was produced.
pub const Modifiers = packed struct(u6) {
    shift: bool = false,
    control: bool = false,
    alt: bool = false,
    super: bool = false,
    caps_lock: bool = false,
    num_lock: bool = false,
};
