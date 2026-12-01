const std = @import("std");

const input_type = @import("Input.zig");
const gamepad_interface = @import("../device/Gamepad.zig");
const keyborad_interface = @import("../device/Keyborad.zig");
const mouse_interface = @import("../device/Mouse.zig");
const window_interface = @import("../device/Window.zig");

/// An event processor that drives a set of action maps.
///
/// Attached maps may use different action enums. Exactly one map is active at
/// a time; `process` drains the given interfaces, updates `input`, and
/// evaluates the active map. Actions are queried by name or by a typed action
/// value against the active map.
pub const Processor = struct {
    const Self = @This();

    /// A type-erased reference to an action map.
    ///
    /// `ActionMap(Action).asMapRef` creates one. A processor stores references,
    /// so maps with different action enum types can be attached together.
    pub const MapRef = struct {
        vptr: *anyopaque,
        vtable: *const MapVTable,
    };

    /// The type-erased operations a processor requires from a map.
    pub const MapVTable = struct {
        update: *const fn (vptr: *anyopaque, processor: *Self) void,
        reset: *const fn (vptr: *anyopaque) void,
        stateByName: *const fn (vptr: *anyopaque, name: []const u8) bool,
    };

    pub const Input = input_type.Input;

    /// The interfaces polled by `process`.
    ///
    /// A `null` interface is disabled for that call.
    pub const Sources = struct {
        window: ?window_interface = null,
        keyboard: ?keyborad_interface = null,
        mouse: ?mouse_interface = null,
        gamepad: ?gamepad_interface = null,
    };

    const Binding = struct {
        name: []u8,
        map: MapRef,
    };

    allocator: std.mem.Allocator,
    bindings: std.ArrayList(Binding) = .empty,
    active_index: ?usize = null,
    input_state: Input = .{},

    /// Creates an empty processor.
    pub fn init(allocator: std.mem.Allocator) Self {
        return .{ .allocator = allocator };
    }

    /// Releases the attachment names.
    ///
    /// Attached maps are not owned and are not deinitialized.
    pub fn deinit(self: *Self) void {
        for (self.bindings.items) |binding| self.allocator.free(binding.name);
        self.bindings.deinit(self.allocator);
        self.* = undefined;
    }

    /// Attaches a map under a name, replacing an existing attachment.
    ///
    /// # Arguments
    /// - `map`: a type-erased map reference; the map must outlive the processor.
    /// - `name`: the attachment name. The processor copies it.
    ///
    /// # Return
    /// `error.OutOfMemory` when the attachment list cannot grow.
    pub fn attach(self: *Self, map: MapRef, name: []const u8) !void {
        for (self.bindings.items, 0..) |*binding, index| {
            if (!std.mem.eql(u8, binding.name, name)) continue;
            if (self.active_index == index) {
                binding.map.vtable.reset(binding.map.vptr);
                map.vtable.reset(map.vptr);
            }
            binding.map = map;
            return;
        }

        const owned_name = try self.allocator.dupe(u8, name);
        errdefer self.allocator.free(owned_name);
        try self.bindings.append(self.allocator, .{ .name = owned_name, .map = map });
    }

    /// Removes an attached map.
    ///
    /// # Return
    /// `true` when a map with the given name was attached.
    pub fn detach(self: *Self, name: []const u8) bool {
        for (self.bindings.items, 0..) |binding, index| {
            if (!std.mem.eql(u8, binding.name, name)) continue;

            const removed = self.bindings.orderedRemove(index);
            if (self.active_index) |active| {
                if (active == index) {
                    removed.map.vtable.reset(removed.map.vptr);
                    self.active_index = null;
                } else if (active > index) {
                    self.active_index = active - 1;
                }
            }
            self.allocator.free(removed.name);
            return true;
        }
        return false;
    }

    /// Activates an attached map and resets both the previous and the new
    /// map's action states.
    ///
    /// # Panic
    /// No map with the given name is attached.
    pub fn select(self: *Self, name: []const u8) void {
        for (self.bindings.items, 0..) |binding, index| {
            if (!std.mem.eql(u8, binding.name, name)) continue;
            if (self.active_index) |active| {
                self.bindings.items[active].map.vtable.reset(self.bindings.items[active].map.vptr);
            }
            binding.map.vtable.reset(binding.map.vptr);
            self.active_index = index;
            return;
        }
        @panic("vfevents: no action map with the requested name is attached");
    }

    /// Deactivates the active map, if any.
    pub fn selectNone(self: *Self) void {
        if (self.active_index) |active| {
            self.bindings.items[active].map.vtable.reset(self.bindings.items[active].map.vptr);
        }
        self.active_index = null;
    }

    /// Returns the active map, or `null` when no map is active.
    pub inline fn activeMap(self: *Self) ?MapRef {
        const index = self.active_index orelse return null;
        return self.bindings.items[index].map;
    }

    /// Returns the name of the active map, or `null` when no map is active.
    pub inline fn activeMapName(self: *const Self) ?[]const u8 {
        const index = self.active_index orelse return null;
        return self.bindings.items[index].name;
    }

    /// Returns whether an action of the active map is active.
    ///
    /// # Arguments
    /// - `name`: the action tag name in the active map's enum.
    ///
    /// # Return
    /// `false` when no map is active, the active map has no action with that
    /// name, or the action is inactive.
    pub fn action(self: *const Self, name: []const u8) bool {
        const index = self.active_index orelse return false;
        return self.bindings.items[index].map.vtable.stateByName(
            self.bindings.items[index].map.vptr,
            name,
        );
    }

    /// Returns whether a typed action of the active map is active.
    ///
    /// # CompileError
    /// `Action` is not an enum type.
    pub fn actionOf(self: *const Self, comptime Action: type, value: Action) bool {
        comptime {
            switch (@typeInfo(Action)) {
                .@"enum" => {},
                else => @compileError("actionOf requires an enum type"),
            }
        }
        return self.action(@tagName(value));
    }

    /// Returns the accumulated input state of the last `process` call.
    pub inline fn input(self: *const Self) *const Input {
        return &self.input_state;
    }

    /// Polls all enabled interfaces, updates the input state, and evaluates
    /// the active map.
    ///
    /// Activation callbacks run in registration order after all events of
    /// the frame have been applied.
    pub fn process(self: *Self, sources: Sources) void {
        self.input_state.beginFrame();

        if (sources.window) |source| {
            while (source.pollEvent()) |event| self.input_state.applyWindow(event);
        }
        if (sources.keyboard) |source| {
            while (source.pollEvent()) |event| self.input_state.applyKeyboard(event);
        }
        if (sources.mouse) |source| {
            while (source.pollEvent()) |event| self.input_state.applyMouse(event);
        }
        if (sources.gamepad) |source| {
            while (source.pollEvent()) |event| self.input_state.applyGamepad(event);
        }

        if (self.active_index) |index| {
            const map = self.bindings.items[index].map;
            map.vtable.update(map.vptr, self);
        }
    }
};
