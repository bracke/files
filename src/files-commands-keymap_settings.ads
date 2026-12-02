with Files.Settings;

--  The live keymap (Files.Commands) and the settings' [shortcuts] section
--  kept in step, and a keymap read from or written to those overrides: the
--  settings pane edits a draft's overrides through a Keymap of its own, and
--  only settings put in force change the live one.
package Files.Commands.Keymap_Settings is

   --  Commands, and a chord for each.
   type Command_Set is array (Command_Id) of Boolean;
   type Command_Chords is array (Command_Id) of Shortcut;

   --  Bind the commands Asked marks to their Chords in Map, by the keymap's
   --  rules (Rebind) and whatever order they were asked in. First each lets
   --  its own chord go, so a chord one gives up is free for another; then
   --  each, in command order, claims its chord; only then does one refused
   --  (its chord held by another command) fall back to its Fallbacks chord,
   --  or stay unbound when that is held too. So a refused command never
   --  takes a chord an accepted one asked for.
   --
   --  @param Map The keymap to change.
   --  @param Asked The commands to bind.
   --  @param Chords The chord each asked command is to have.
   --  @param Fallbacks The chord each takes when its own is refused.
   --  @param Refused Out: the asked commands whose Chords was refused.
   procedure Bind_Together
     (Map       : in out Keymap;
      Asked     : Command_Set;
      Chords    : Command_Chords;
      Fallbacks : Command_Chords;
      Refused   : out Command_Set);

   --  The keymap Overrides describe, bound by the keymap's rules (Rebind).
   --  An override for a command this build does not know, or with a combo
   --  it cannot read (a typo), is dropped: the command keeps its default
   --  binding rather than losing it or taking whatever the rest names. The
   --  overrides are bound together (Bind_Together), so their order in the
   --  section does not matter: one whose chord another command holds (two
   --  entries merged onto one chord go to the command first in the
   --  catalog) is dropped the same way, the command keeping its default
   --  binding, or none when that is held too; one equal to the default is
   --  no override. An empty combo is an explicit unbind. When a command
   --  names two entries, the last is its override.
   --
   --  @param Overrides A settings [shortcuts] section.
   --  @return The keymap they describe.
   function Keymap_Of (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector) return Keymap;

   --  The [shortcuts] section that describes Map: one entry per command Map
   --  overrides, in command order; an explicit unbind is an empty combo.
   --
   --  @param Map The keymap.
   --  @return Its overrides as the settings hold them.
   function Overrides_Of (Map : Keymap) return Files.Settings.Shortcut_Override_Vectors.Vector;

   --  Put Settings' shortcut overrides in force as the live keymap, then
   --  hold them as the live keymap reads (Overrides_Of): an entry Keymap_Of
   --  drops is dropped from Settings too. A command whose override was
   --  refused writes no entry -- not the unbind a fallback that was held too
   --  left it with -- so it has its default again once the clash is gone.
   --
   --  @param Settings Settings whose overrides take effect, updated in place.
   procedure Apply_Shortcut_Overrides (Settings : in out Files.Settings.Settings_Model);

end Files.Commands.Keymap_Settings;
