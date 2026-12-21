- [x] Bourne shell prototype
  - This can't do everything and the end result is going to break, so I need some native tooling because BSON is so shitty that nobody who can code actually cares about it, so I don't have any command-line tools on hand.
- [x] v0.1: Native code CLI, written in Zig, with a Windows build.
- [ ] v1.0: The "real thing", will will be that as a single .exe with a GUI, and will probably be written with Zig (because LLMs are bad at C, and it's likely that one will break things if I go with C)

I will do what I can to make sure this works nicely in Wine with the Linux version of Resonite.
But I'll also provide a portable CLI version.

I will eventually track down someone who can do a Korean localisation.

## Native CLI

Titled `rrb` ("restore-reso-backup")

Subtools for v0.1:

- [x] `rrb` - Same as `rrb --help`.
- [x] `rrb --help` - Show help.
- [x] `rrb path/to/backup/directory list` - Lists all items that can be recovered, based on where they are in the inventory directory tree.
- [x] `rrb path/to/backup/directory pack R-item-id path/to/output-package.resonitepackage` - Packs an item into a resonitepackage.

Stuff to work on for v0.2:

- [ ] Unbork licensing and documentation
- [ ] Detect basic corrupted backups with the `list` command
- [ ] Make proper source code package (.tar.gz)
- [ ] Embed source code package into binary builds
  - `rrb --extract-source`
- [ ] Make amd64 Windows binary

## The "real thing" (Win32 native GUI)

Same title, but if you're building for Windows, there's a good chance you only know how to use a GUI.

- `rrb` - Spawn GUI (this differs from the CLI).
- `rrb path/to/backup/directory` - Spawn GUI and open the provided backup directory.
- The rest: As per the CLI.

I will be making use of comctl32 here. Yep, this is going to be a raw native Win32 GUI.
