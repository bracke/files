with Ada.Strings.Unbounded;

package body Files.Commands.Keymap_Settings is

   use Ada.Strings.Unbounded;

   procedure Bind_Together
     (Map       : in out Keymap;
      Asked     : Command_Set;
      Chords    : Command_Chords;
      Fallbacks : Command_Chords;
      Refused   : out Command_Set) is
   begin
      Refused := [others => False];
      for Id in Registered_Command_Id loop
         if Asked (Id) then
            Set_Shortcut_Override (Map, Id, (others => <>));
         end if;
      end loop;
      for Id in Registered_Command_Id loop
         if Asked (Id) and then Rebind (Map, Id, Chords (Id)) = Conflict then
            Refused (Id) := True;
         end if;
      end loop;
      for Id in Registered_Command_Id loop
         if Refused (Id) then
            declare
               --  Conflict too: it stays unbound, as the first pass left it.
               Fallen_Back : constant Rebind_Outcome := Rebind (Map, Id, Fallbacks (Id));
               pragma Unreferenced (Fallen_Back);
            begin
               null;
            end;
         end if;
      end loop;
   end Bind_Together;

   --  The keymap Overrides describe, and which of them were refused.
   procedure Resolve
     (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector;
      Map       : out Keymap;
      Refused   : out Command_Set)
   is
      Asked     : Command_Set := [others => False];
      Chords    : Command_Chords := [others => (others => <>)];
      Defaults  : Command_Chords := [others => (others => <>)];
   begin
      --  Overrides were merged command by command (another process's and
      --  this one's), so they may break the keymap's rules: two commands on
      --  one chord, or a chord equal to the default stored as an override.
      for Entry_Value of Overrides loop
         declare
            Id : constant Command_Id := Id_For_Identifier (To_String (Entry_Value.Command));
         begin
            if Id in Registered_Command_Id and then Is_Valid_Shortcut_Text (To_String (Entry_Value.Combo)) then
               Asked (Id)  := True;
               Chords (Id) := Parse_Shortcut (To_String (Entry_Value.Combo));
            end if;
         end;
      end loop;
      for Id in Registered_Command_Id loop
         Defaults (Id) := Default_Shortcut_For (Id);
      end loop;
      Map := Default_Keymap;
      Bind_Together (Map, Asked, Chords, Defaults, Refused);
   end Resolve;

   function Keymap_Of (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector) return Keymap is
      Result  : Keymap;
      Refused : Command_Set;
   begin
      Resolve (Overrides, Result, Refused);
      return Result;
   end Keymap_Of;

   function Overrides_Of (Map : Keymap) return Files.Settings.Shortcut_Override_Vectors.Vector is
      Result : Files.Settings.Shortcut_Override_Vectors.Vector;
   begin
      for Id in Registered_Command_Id loop
         declare
            Is_Set : Boolean;
            Value  : constant Shortcut := Shortcut_Override (Map, Id, Is_Set);
         begin
            if Is_Set then
               Result.Append
                 (Files.Settings.Shortcut_Override'
                    (Command => To_Unbounded_String (Identifier (Id)),
                     Combo   => To_Unbounded_String (Shortcut_Text (Value))));
            end if;
         end;
      end loop;
      return Result;
   end Overrides_Of;

   procedure Apply_Shortcut_Overrides (Settings : in out Files.Settings.Settings_Model) is
      Map     : Keymap;
      Refused : Command_Set;
      Kept    : Files.Settings.Shortcut_Override_Vectors.Vector;
   begin
      Resolve (Settings.Shortcut_Overrides, Map, Refused);
      Set_Live_Keymap (Map);
      for Entry_Value of Overrides_Of (Map) loop
         if not Refused (Id_For_Identifier (To_String (Entry_Value.Command))) then
            Kept.Append (Entry_Value);
         end if;
      end loop;
      Settings.Shortcut_Overrides := Kept;
   end Apply_Shortcut_Overrides;

end Files.Commands.Keymap_Settings;
