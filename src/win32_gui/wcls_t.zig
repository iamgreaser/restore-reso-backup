//! Win32 window class management.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui_wcls_t);
const Io = std.Io;

const C = @import("C");

const win32_gui = @import("../win32_gui.zig");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;

pub const decl_options_t = struct {
    pub const style_t = packed struct(C.UINT) {
        //
        vredraw: bool = false,
        hredraw: bool = false,
        _pad02: u1 = 0,
        dblclks: bool = false,
        _pad04: u1 = 0,
        // Not sure how the device context allocation flags work yet, so I won't be batching these all into a single enum yet.
        owndc: bool = false,
        classdc: bool = false,
        parentdc: bool = false,
        _pad08: u1 = 0,
        noclose: bool = false,
        _pad10: u1 = 0,
        savebits: bool = false,
        bytealign: enum(u2) {
            //bytealignclient: bool = false,
            //bytealignwindow: bool = false,
            none = 0,
            client = 0x01,
            window = 0x02,
        } = .none,
        globalclass: bool = false,
        _pad15: u17 = 0,
    };

    name: []const u8,
    style: style_t,
    wndproc: C.WNDPROC,
    cls_extra_t: type = void,
    wnd_extra_t: type = void,
    menu_name: ?[]const u8 = null,
};
pub fn wcls_t_fn(comptime decl_options: decl_options_t) type {
    return struct {
        const wcls_t = @This();
        native: C.WNDCLASSW = .{
            .style = @bitCast(decl_options.style),
            .lpfnWndProc = decl_options.wndproc,
            .cbClsExtra = @sizeOf(decl_options.cls_extra_t),
            .cbWndExtra = @sizeOf(decl_options.wnd_extra_t),
            .hInstance = null, // TO BE FILLED IN
            .hIcon = null, // TO BE FILLED IN
            .hCursor = null, // TO BE FILLED IN
            .hbrBackground = null, // TO BE FILLED IN
            .lpszMenuName = if (decl_options.menu_name) |menu_name|
                &rrb.UTF16Z(menu_name)
            else
                null,
            .lpszClassName = &rrb.UTF16Z("rrb-main"),
        },

        pub const init_options_t = struct {};
        pub fn init(wcls: *wcls_t, options: init_options_t) !void {
            _ = options;

            // Win32 SDK: "An application must not register a window class for a window using a system brush."
            // That's probably legal now, but still wrong. So let's do it right instead.
            const bg_brush = C.CreateSolidBrush(C.GetSysColor(C.COLOR_BTNFACE)) orelse return win32_gui.show_error(error.StartupFailed, "Could not create background brush", .{});
            {
                errdefer _ = C.DeleteObject(bg_brush);
                // If you can register a class successfully, then DO NOT DELETE THE BRUSH! The brush will be deleted when the class is properly deleted.
                wcls.native.hInstance = win32_gui.win32_instance;
                wcls.native.hbrBackground = bg_brush;
                if (C.RegisterClassW(&wcls.native) == 0) {
                    return win32_gui.show_error(error.StartupFailed, "Could not register window class", .{});
                }
            }
        }

        pub fn deinit(wcls: *wcls_t) void {
            _ = C.UnregisterClassW(wcls.native.lpszClassName, wcls.native.hInstance);
        }
    };
}
