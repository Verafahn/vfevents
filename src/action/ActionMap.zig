const std = @import("std");

const processor_type = @import("Processor.zig");

const log = std.log.scoped(.@"vfevents:action");

const Processor = processor_type.Processor;

/// Creates an action map: a set of named intents and their callbacks.
///
/// # CompileError
/// `Action` is not an enum type.
pub fn ActionMap(comptime Action: type) type {
    comptime {
        switch (@typeInfo(Action)) {
            .@"enum" => {},
            else => @compileError("ActionMap requires an enum type for Action"),
        }
    }

    return struct {
        const Self = @This();

        /// Decides whether an action is active for the current frame.
        pub const WhenFn = *const fn (context: ?*anyopaque, processor: *Processor) bool;

        /// Invoked when an action becomes active.
        pub const ThenFn = *const fn (context: ?*anyopaque, processor: *Processor) void;

        /// The callbacks registered for one action.
        pub const Entry = struct {
            when: ?WhenFn = null,
            then: ?ThenFn = null,
            context: ?*anyopaque = null,
        };

        /// The arguments of `register`.
        pub const Registration = struct {
            action: Action,
            when: ?WhenFn = null,
            then: ?ThenFn = null,
            context: ?*anyopaque = null,
        };

        allocator: std.mem.Allocator,
        entries: std.EnumArray(Action, ?Entry),
        order: std.ArrayList(Action) = .empty,
        states: std.EnumSet(Action) = .empty,

        /// Creates an empty map.
        pub fn init(allocator: std.mem.Allocator) Self {
            return .{
                .allocator = allocator,
                .entries = .initFill(null),
            };
        }

        /// Releases the map's registration order.
        pub fn deinit(self: *Self) void {
            self.order.deinit(self.allocator);
            self.* = undefined;
        }

        /// Registers or replaces the callbacks of an action.
        ///
        /// Replacing an existing registration preserves its position in
        /// registration order.
        ///
        /// # Return
        /// `error.OutOfMemory` when the registration order cannot grow.
        pub fn register(self: *Self, registration: Registration) !void {
            const replacing = self.entries.get(registration.action) != null;
            if (!replacing) {
                try self.order.append(self.allocator, registration.action);
            }
            self.entries.set(registration.action, .{
                .when = registration.when,
                .then = registration.then,
                .context = registration.context,
            });
            if (replacing) {
                log.debug("updated registration of action '{s}'", .{@tagName(registration.action)});
            } else {
                log.debug("registered action '{s}'", .{@tagName(registration.action)});
            }
        }

        /// Removes the callbacks of an action.
        ///
        /// # Return
        /// `true` when the action was registered.
        pub fn unregister(self: *Self, action: Action) bool {
            if (self.entries.get(action) == null) return false;
            self.entries.set(action, null);
            for (self.order.items, 0..) |value, index| {
                if (value == action) {
                    _ = self.order.orderedRemove(index);
                    break;
                }
            }
            log.debug("unregistered action '{s}'", .{@tagName(action)});
            return true;
        }

        /// Returns whether the action has registered callbacks.
        pub inline fn isRegistered(self: *const Self, action: Action) bool {
            return self.entries.get(action) != null;
        }

        /// Returns whether the action is active.
        pub inline fn state(self: *const Self, action: Action) bool {
            return self.states.contains(action);
        }

        /// Returns whether the action with the given tag name is active.
        ///
        /// # Return
        /// `false` when `Action` has no field named `name`.
        pub fn stateByName(self: *const Self, name: []const u8) bool {
            inline for (@typeInfo(Action).@"enum".field_names) |field_name| {
                if (std.mem.eql(u8, name, field_name)) {
                    return self.states.contains(@field(Action, field_name));
                }
            }
            return false;
        }

        /// Deactivates all actions.
        pub fn reset(self: *Self) void {
            self.states = .empty;
        }

        /// Returns a type-erased reference to this map.
        pub fn asMapRef(self: *Self) Processor.MapRef {
            return .{ .vptr = self, .vtable = &map_vtable };
        }

        /// Re-evaluates all actions and invokes activation callbacks.
        ///
        /// This is called by `Processor.process`; applications normally do
        /// not call it directly.
        pub fn update(self: *Self, processor: *Processor) void {
            var next_states: std.EnumSet(Action) = .empty;
            for (self.order.items) |action| {
                const entry = self.entries.get(action) orelse continue;
                const when = entry.when orelse continue;
                if (when(entry.context, processor)) next_states.insert(action);
            }

            const previous_states = self.states;
            self.states = next_states;

            for (self.order.items) |action| {
                if (previous_states.contains(action)) continue;
                if (!next_states.contains(action)) continue;
                const entry = self.entries.get(action) orelse continue;
                const then = entry.then orelse continue;
                log.debug("action '{s}' activated", .{@tagName(action)});
                then(entry.context, processor);
            }
        }

        fn updateRef(vptr: *anyopaque, processor: *Processor) void {
            const self: *Self = @ptrCast(@alignCast(vptr));
            self.update(processor);
        }

        fn resetRef(vptr: *anyopaque) void {
            const self: *Self = @ptrCast(@alignCast(vptr));
            self.reset();
        }

        fn stateByNameRef(vptr: *anyopaque, name: []const u8) bool {
            const self: *const Self = @ptrCast(@alignCast(vptr));
            return self.stateByName(name);
        }

        const map_vtable: Processor.MapVTable = .{
            .update = updateRef,
            .reset = resetRef,
            .stateByName = stateByNameRef,
        };
    };
}
