#
# Build script for bundling everything into a package.
# This assumes that you are using a typical Linux setup.
#

#
# Package setup.
#
PKG_NAME_SHORT::=rrb
PKG_VERSION::=0.1.0+dev

PKG_NAME_FULL::=$(PKG_NAME_SHORT)-v$(PKG_VERSION)
DISTDIR_PREFIX::=zig-out/dist/
DISTDIR::=$(DISTDIR_PREFIX)$(PKG_NAME_FULL)/

#
# Tool declarations.
#
INSTALL::=install
TAR::=tar
ZIG::=zig
ZIP::=zip

#
# This is the default target. It must come first.
#
.PHONY: all
all: build-all

#
# This is where we start making our dependencies.
#
BUILD_ALL_DEPS::=
CLEAN_DEPS::=

#
# Directories to create.
#

zig-out/build/ $(DISTDIR_PREFIX) $(DISTDIR):
	$(INSTALL) -D -d $@

#
# Source files for `zig build`.
#

SOURCES::=\
	build.zig \
	build.zig.zon \
	$(wildcard src/*.zig) \
	src/c_includes.h \
	\
	3rdparty/brotli/LICENSE \
	$(wildcard 3rdparty/brotli/c/common/*.c) \
	$(wildcard 3rdparty/brotli/c/common/*.h) \
	$(wildcard 3rdparty/brotli/c/dec/*.c) \
	$(wildcard 3rdparty/brotli/c/dec/*.h) \
	$(wildcard 3rdparty/brotli/c/enc/*.c) \
	$(wildcard 3rdparty/brotli/c/enc/*.h) \
	$(wildcard 3rdparty/brotli/c/include/brotli/*.h) \
	#

#
# Files to put into the archive.
#

ARCHIVE_FILES::= \
	$(DISTDIR)rrb-linux-amd64 \
	$(DISTDIR)rrb.exe \
	\
	$(DISTDIR)Makefile \
	$(DISTDIR)README.md \
	$(patsubst %,$(DISTDIR)%,$(wildcard README.*.md)) \
	$(patsubst %,$(DISTDIR)%,$(wildcard docs/*.md)) \
	\
	$(patsubst %,$(DISTDIR)%,$(SOURCES)) \
	#

BUILD_ALL_DEPS::=$(DISTDIR_PREFIX)$(PKG_NAME_FULL).zip
$(DISTDIR_PREFIX)$(PKG_NAME_FULL).zip: $(ARCHIVE_FILES)
	(cd $(DISTDIR_PREFIX) && $(ZIP) $(patsubst $(DISTDIR_PREFIX)%,%,$@) $(patsubst $(DISTDIR_PREFIX)%,%,$^))

$(DISTDIR)rrb-linux-amd64: zig-out/build/x86_64-linux-musl/bin/rrb | $(DISTDIR)
	$(INSTALL) -D -m0755 $< $@
$(DISTDIR)rrb.exe: zig-out/build/x86_64-windows-gnu/bin/rrb.exe | $(DISTDIR)
	$(INSTALL) -D -m0755 $< $@

$(DISTDIR)Makefile: Makefile | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)%.md: %.md | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)docs/%.md: docs/%.md | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)%.zig: %.zig | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)%.zig.zon: %.zig.zon | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)%.c: %.c | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)%.h: %.h | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@
$(DISTDIR)3rdparty/brotli/LICENSE: 3rdparty/brotli/LICENSE | $(DISTDIR)
	$(INSTALL) -D -m0644 $< $@

#
# Main `zig build` targets for amd64 Linux (static) and amd64 Windows.
#

zig-out/build/x86_64-linux-musl/bin/rrb: build.zig $(SOURCES) | zig-out/build/
	$(ZIG) build -Dtarget=x86_64-linux-musl -Doptimize=small -Dcpu=x86_64 --prefix zig-out/build/x86_64-linux-musl

zig-out/build/x86_64-windows-gnu/bin/rrb.exe: build.zig $(SOURCES) | zig-out/build/
	$(ZIG) build -Dtarget=x86_64-windows-gnu -Doptimize=small -Dcpu=x86_64 --prefix zig-out/build/x86_64-windows-gnu

#
# And now we can define our other target.
#
.PHONY: build-all clean distclean
build-all: $(BUILD_ALL_DEPS)
clean: $(CLEAN_DEPS)
