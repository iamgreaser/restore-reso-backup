//! Win32 GUI interface.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui);
const Io = std.Io;

const C = @import("C");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;
const record_t = rrb.record_t;
const record_uri_t = rrb.record_uri_t;

pub const wcls_t = @import("win32_gui/wcls_t.zig").wcls_t_fn;
pub const hwnd_t = @import("win32_gui/hwnd_t.zig");

pub var win32_instance: C.HMODULE = undefined;

var main_cls: wcls_t(.{
    .name = "rrb-main",
    .style = .{
        .hredraw = true,
        .vredraw = true,
        .bytealign = .client,
    },
    .wnd_style = .{
        .main = .overlapped,
        .frame = .caption,
        .sysmenu = true,
        .thickframe = true,
        .split0 = .{ .window = .{
            .minimizebox = true,
            .maximizebox = true,
        } },
    },
    .wndproc = main_wndproc,
}) = .{};
var main_hwnd: hwnd_t = undefined;

pub fn run_gui(init: std.process.Init, initial_dir_path: ?[]const u8) !u8 {
    _ = init;
    log.debug("initial_dir_path = \"{s}\"", .{initial_dir_path orelse "(null)"});

    win32_instance = C.GetModuleHandleW(null) orelse return show_error(error.StartupFailed, "Could not get module handle", .{});

    try main_cls.init(.{});
    defer main_cls.deinit();

    main_hwnd = try main_cls.create_window(.{
        //
        .parent = null,
        .title = &rrb.UTF16Z("restore-reso-backup"),
        .xlen = 480,
        .ylen = 360,
    });
    defer main_hwnd.destroy();
    try main_hwnd.set_visible(true);

    while (true) {
        var msg: C.MSG = undefined;
        switch (C.GetMessageW(&msg, null, 0, 0)) {
            // TRUE = not WM_QUIT
            C.TRUE => {},

            // FALSE = WM_QUIT
            C.FALSE => return 0,

            // -1 = error, but let's catch everything
            else => return show_error(error.GetMessageFailed, "GetMessage() failed", .{}),
        }
        _ = C.TranslateMessage(&msg);
        _ = C.DispatchMessageW(&msg);
    }
}

pub fn show_error(comptime e: anytype, comptime msg: []const u8, args: anytype) @TypeOf(e) {
    // TODO: FIXME: Error messages need to show up via MessageBoxW()
    log.err(msg, args);
    return e;
}

fn main_wndproc(hwnd: C.HWND, umsg: C.UINT, wparam: C.WPARAM, lparam: C.LPARAM) callconv(.c) C.LRESULT {
    return switch (umsg) {
        C.WM_DESTROY => {
            C.PostQuitMessage(0);
            return 0;
        },
        else => C.DefWindowProcW(hwnd, umsg, wparam, lparam),
    };
}
