//! Win32 window class management.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui_wcls_t);
const Io = std.Io;

const C = @import("C");

const win32_gui = @import("../win32_gui.zig");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;

pub const special_styles = struct {
    pub const static_style_t = packed struct(u16) {
        type: enum(u5) {
            left = 0x00,
            center = 0x01,
            right = 0x02,
            icon = 0x03,
            blackrect = 0x04,
            grayrect = 0x05,
            whiterect = 0x06,
            blackframe = 0x07,
            grayframe = 0x08,
            whiteframe = 0x09,
            // useritem = 0x0A,
            simple = 0x0B,
            leftnowordwrap = 0x0C,
            // ownerdraw = 0x0D,
            bitmap = 0x0E,
            enhmetafile = 0x0F, // SS_METAPICT?
            // etchedhoriz = 0x10,
            // etchedvert = 0x11,
            // etchedframe = 0x12,
        } = .left,
        _pad05: u1 = 0,
        _pad06: u1 = 0, // realsizecontrol: bool = false,
        noprefix: bool = false,
        notify: bool = false,
        centerimage: bool = false,
        rightjust: bool = false, // SS_RIGHTIMAGE?
        _pad11: u1 = 0, // realsizeimage: bool = false,
        _pad12: u1 = 0, // sunken: bool = false,
        _pad13: u1 = 0, // editcontrol: bool = false,
        ellipsis: enum(u2) {
            none = 0x0,
            // end = 0x1,
            // path = 0x2,
            // word = 0x3,
        } = .none,
    };
};

pub const superdecl_options_t = struct {
    wnd_special_style_t: type = packed struct(u16) {
        _pad0: u16 = 0,
    },
};
pub fn decl_options_t(superdecl_options: superdecl_options_t) type {
    return struct {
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

        // From the mingw-w64 winuser.h header:
        // Aliases:
        //#define WS_TILED WS_OVERLAPPED
        //#define WS_ICONIC WS_MINIMIZE
        //#define WS_SIZEBOX WS_THICKFRAME
        //#define WS_CHILDWINDOW (WS_CHILD)
        // And shortcuts:
        //#define WS_TILEDWINDOW WS_OVERLAPPEDWINDOW
        //#define WS_OVERLAPPEDWINDOW (WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX)
        //#define WS_POPUPWINDOW (WS_POPUP | WS_BORDER | WS_SYSMENU)
        pub const wnd_style_t = packed struct(C.DWORD) {
            special: superdecl_options.wnd_special_style_t = .{},
            // This meaning changes depending on if this is a child window or a "proper" window.
            split0: packed union(u2) {
                child: packed struct(u2) {
                    tabstop: bool = false,
                    group: bool = false,
                },
                window: packed struct(u2) {
                    maximizebox: bool = false,
                    minimizebox: bool = false,
                },
            } = .{ .child = .{} },
            thickframe: bool = false, // AKA sizebox.
            sysmenu: bool = false,
            hscroll: bool = false,
            vscroll: bool = false,
            frame: enum(u2) {
                none = 0,
                dlgframe = 0x01,
                border = 0x02,
                caption = 0x03,
            } = .none,
            maximize: bool = false,
            clipchildren: bool = false,
            clipsiblings: bool = false,
            disabled: bool = false,
            visible: bool = false,
            minimize: bool = false,
            // bits 30,31
            main: enum(u2) {
                overlapped = 0,
                child = 0x01,
                popup = 0x02,
            } = .overlapped,
        };
        pub const wnd_ex_style_t = packed struct(C.DWORD) {
            dlgmodalframe: bool = false,
            _pad01: u1 = 0,
            noparentnotify: bool = false,
            topmost: bool = false,
            acceptfiles: bool = false,
            transparent: bool = false,
            mdichild: bool = false,
            toolwindow: bool = false,
            windowedge: bool = false,
            clientedge: bool = false,
            contexthelp: bool = false,
            _pad11: u1 = 0,
            horiz_align: enum(u1) {
                left = 0,
                right = 1,
            } = .left,
            horiz_reading: enum(u1) {
                ltr = 0,
                rtl = 1,
            } = .ltr,
            horiz_scrollbar: enum(u1) {
                right = 0,
                left = 1,
            } = .right,
            _pad15: u1 = 0,
            controlparent: bool = false,
            staticedge: bool = false,
            appwindow: bool = false,
            _pad19: u13 = 0,
        };

        name: []const u8,
        style: style_t,
        wnd_style: wnd_style_t,
        wnd_ex_style: wnd_ex_style_t = .{},
        wndproc: C.WNDPROC,
        cls_extra_t: type = void,
        wnd_extra_t: type = void,
        menu_name: ?[]const u8 = null,
    };
}
pub fn wcls_t_fn(comptime superdecl_options: superdecl_options_t, comptime decl_options: decl_options_t(superdecl_options)) type {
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
            .lpszClassName = &rrb.UTF16Z(decl_options.name),
        },

        pub const init_options_t = struct {};
        pub fn init(wcls: *wcls_t, options: init_options_t) !void {
            _ = options;
            wcls.native.hInstance = win32_gui.win32_instance;
            wcls.native.hbrBackground = @ptrFromInt(1 + C.COLOR_BTNFACE);
            if (C.RegisterClassW(&wcls.native) == 0) {
                return win32_gui.show_error(error.StartupFailed, "Could not register window class", .{});
            }
        }

        pub const builtin_options_t = struct {};
        pub fn builtin(comptime options: builtin_options_t) wcls_t {
            _ = options;
            // Set up a dummy declaration because we don't care about it in builtins
            return .{};
        }

        pub fn deinit(wcls: *wcls_t) void {
            _ = C.UnregisterClassW(wcls.native.lpszClassName, wcls.native.hInstance);
        }

        pub const wnd_options_t = struct {
            parent: win32_gui.hwnd_t,
            title: [:0]const u16,
            xlen: c_int,
            ylen: c_int,
            x: c_int = C.CW_USEDEFAULT,
            y: c_int = C.CW_USEDEFAULT,
            param: ?*decl_options.wnd_extra_t = null,
            hmenu: ?*anyopaque = null, // can be a child identifier for messages rather than an HMENU handle
        };
        pub fn create_window(wcls: *const wcls_t, options: wnd_options_t) !win32_gui.hwnd_t {
            var r: C.RECT = .{
                .left = 0,
                .top = 0,
                .right = options.xlen,
                .bottom = options.ylen,
            };
            _ = C.AdjustWindowRectEx(
                &r,
                @bitCast(decl_options.wnd_style),
                if (wcls.native.lpszMenuName != null) C.TRUE else C.FALSE,
                @bitCast(decl_options.wnd_ex_style),
            );
            const hwnd = C.CreateWindowExW(
                @bitCast(decl_options.wnd_ex_style),
                wcls.native.lpszClassName,
                options.title,
                @bitCast(decl_options.wnd_style),
                options.x,
                options.y,
                r.right - r.left,
                r.bottom - r.top,
                options.parent.handle,
                @ptrCast(@alignCast(options.hmenu)),
                wcls.native.hInstance,
                options.param,
            ) orelse return win32_gui.show_error(error.StartupFailed, "Could not create window", .{});
            return .{
                .handle = hwnd,
            };
        }
    };
}
