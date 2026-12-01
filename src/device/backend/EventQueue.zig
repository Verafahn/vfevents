const std = @import("std");

const log = std.log.scoped(.vfevents);

/// A fixed-capacity FIFO queue of events.
///
/// When the queue is full, the oldest event is dropped.
///
/// # CompileError
/// `capacity` is zero.
pub fn EventQueue(comptime Event: type, comptime capacity: usize) type {
    comptime {
        if (capacity == 0) @compileError("event queue capacity must be greater than zero");
    }
    return struct {
        const Self = @This();

        buffer: [capacity]Event = undefined,
        head: usize = 0,
        len: usize = 0,

        /// Appends an event, dropping the oldest one when the queue is full.
        pub fn push(self: *Self, event: Event) void {
            if (self.len == capacity) {
                log.warn("event queue overflow (capacity {d}): dropping the oldest event", .{capacity});
                self.buffer[self.head] = event;
                self.head = (self.head + 1) % capacity;
                return;
            }
            self.buffer[(self.head + self.len) % capacity] = event;
            self.len += 1;
        }

        /// Removes and returns the oldest event, or `null` when the queue is empty.
        pub fn pop(self: *Self) ?Event {
            if (self.len == 0) return null;
            const event = self.buffer[self.head];
            self.head = (self.head + 1) % capacity;
            self.len -= 1;
            return event;
        }

        /// Removes all queued events.
        pub fn clear(self: *Self) void {
            self.head = 0;
            self.len = 0;
        }
    };
}
