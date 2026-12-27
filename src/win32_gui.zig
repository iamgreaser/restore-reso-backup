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

pub var win32_instance: C.HMODULE = undefined;
pub var bg_brush: C.HBRUSH = undefined;
pub var bg_brush_users: u32 = 0;

var main_cls: wcls_t(.{
    .name = "rrb-main",
    .style = .{
        .hredraw = true,
        .vredraw = true,
        .bytealign = .client,
    },
    .wndproc = main_wndproc,
}) = .{};
var main_hwnd: C.HWND = undefined;

pub fn run_gui(init: std.process.Init, initial_dir_path: ?[]const u8) !u8 {
    _ = init;
    log.debug("initial_dir_path = \"{s}\"", .{initial_dir_path orelse "(null)"});

    win32_instance = C.GetModuleHandleW(null) orelse return show_error(error.StartupFailed, "Could not get module handle", .{});

    try main_cls.init(.{});
    defer main_cls.deinit();

    var main_rect: C.RECT = .{
        .left = 0,
        .top = 0,
        .right = 480,
        .bottom = 360,
    };
    const main_window_style: C.DWORD = C.WS_OVERLAPPEDWINDOW;
    const main_window_exstyle: C.DWORD = 0;
    _ = C.AdjustWindowRectEx(&main_rect, main_window_style, C.FALSE, main_window_exstyle);
    main_hwnd = C.CreateWindowExW(
        main_window_exstyle,
        main_cls.native.lpszClassName,
        &rrb.UTF16Z("restore-reso-backup"),
        main_window_style,
        C.CW_USEDEFAULT,
        C.CW_USEDEFAULT,
        main_rect.right - main_rect.left,
        main_rect.bottom - main_rect.top,
        null,
        null,
        main_cls.native.hInstance,
        null,
    ) orelse return show_error(error.StartupFailed, "Could not create window", .{});
    defer _ = C.DestroyWindow(main_hwnd);

    _ = C.ShowWindow(main_hwnd, C.SW_SHOW);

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
