//! Win32 window handle management.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui_hwnd_t);
const Io = std.Io;

const C = @import("C");

const win32_gui = @import("../win32_gui.zig");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;

const hwnd_t = @This();
handle: C.HWND,

pub const none: hwnd_t = .{ .handle = null };

pub fn destroy(hwnd: *hwnd_t) void {
    _ = C.DestroyWindow(hwnd.handle);
}

pub fn set_visible(hwnd: *hwnd_t, state: bool) !void {
    _ = C.ShowWindow(hwnd.handle, switch (state) {
        true => C.SW_SHOW,
        false => C.SW_HIDE,
    });
}
