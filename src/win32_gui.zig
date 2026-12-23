//! Win32 GUI interface.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui);
const Io = std.Io;

const C = @import("C");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;
const record_t = rrb.record_t;
const record_uri_t = rrb.record_uri_t;

var win32_instance: C.HMODULE = undefined;
var main_cls_spec: C.WNDCLASSW = .{
    .style = C.CS_BYTEALIGNCLIENT | C.CS_HREDRAW | C.CS_VREDRAW,
    .lpfnWndProc = main_wndproc,
    .cbClsExtra = 0,
    .cbWndExtra = 0,
    .hInstance = null, // TO BE FILLED IN
    .hIcon = null, // TO BE FILLED IN
    .hCursor = null, // TO BE FILLED IN
    .hbrBackground = null, // TO BE FILLED IN
    .lpszMenuName = null,
    .lpszClassName = &[_:0]u16{ 'r', 'r', 'b', '-', 'm', 'a', 'i', 'n' },
    //
};
var bg_brush: C.HBRUSH = undefined;
var main_hwnd: C.HWND = undefined;

pub fn run_gui(init: std.process.Init, initial_dir_path: ?[]const u8) !u8 {
    _ = init;
    log.debug("initial_dir_path = \"{s}\"", .{initial_dir_path orelse "(null)"});

    win32_instance = C.GetModuleHandleW(null) orelse return show_error(error.StartupFailed, "Could not get module handle", .{});

    // Win32 SDK: "An application must not register a window class for a window using a system brush."
    // That's probably legal now, but still wrong. So let's do it right instead.
    bg_brush = C.CreateSolidBrush(C.GetSysColor(C.COLOR_BTNFACE)) orelse return show_error(error.StartupFailed, "Could not create background brush", .{});
    {
        // If you can register a class successfully, then DO NOT DELETE THE BRUSH! The brush will be deleted when the class is properly deleted.
        errdefer _ = C.DeleteObject(bg_brush);
        main_cls_spec.hInstance = win32_instance;
        main_cls_spec.hbrBackground = bg_brush;
        if (C.RegisterClassW(&main_cls_spec) == 0) {
            return show_error(error.StartupFailed, "Could not register window class", .{});
        }
    }
    defer _ = C.UnregisterClassW(main_cls_spec.lpszClassName, main_cls_spec.hInstance);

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
        main_cls_spec.lpszClassName,
        &[_:0]u16{ 'r', 'e', 's', 't', 'o', 'r', 'e', '-', 'r', 'e', 's', 'o', '-', 'b', 'a', 'c', 'k', 'u', 'p' },
        main_window_style,
        C.CW_USEDEFAULT,
        C.CW_USEDEFAULT,
        main_rect.right - main_rect.left,
        main_rect.bottom - main_rect.top,
        null,
        null,
        main_cls_spec.hInstance,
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
