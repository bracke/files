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
      use type Files.Settings.Shortcut_Override_Vectors.Vector;
      Map     : Keymap;
      Refused : Command_Set;
      Kept    : Files.Settings.Shortcut_Override_Vectors.Vector;
   begin
      Resolve (Settings.Shortcut_Overrides, Map, Refused);
      Set_Live_Keymap (Map);
      Kept := Overrides_Of (Map);
      --  A refused command's entry (the unbind a held fallback left it
      --  with) goes only while what remains still loads back as Map: else
      --  its default would come back over the chord another command holds.
      for Id in Registered_Command_Id loop
         if Refused (Id) then
            declare
               Without : Files.Settings.Shortcut_Override_Vectors.Vector;
            begin
               for Entry_Value of Kept loop
                  if Id_For_Identifier (To_String (Entry_Value.Command)) /= Id then
                     Without.Append (Entry_Value);
                  end if;
               end loop;
               if Without /= Kept and then Keymap_Of (Without) = Map then
                  Kept := Without;
               end if;
            end;
         end if;
      end loop;
      Settings.Shortcut_Overrides := Kept;
   end Apply_Shortcut_Overrides;

   procedure Rebind_Edits
     (Merged : in out Files.Settings.Shortcut_Override_Vectors.Vector;
      Draft  : Files.Settings.Shortcut_Override_Vectors.Vector;
      Before : Files.Settings.Shortcut_Override_Vectors.Vector;
      After  : Files.Settings.Shortcut_Override_Vectors.Vector;
      Clash  : out Boolean)
   is
      use type Files.Settings.Shortcut_Override_Vectors.Vector;

      --  The entries Overrides holds for Command, in their order.
      function Entries_Of
        (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector;
         Command   : Unbounded_String)
         return Files.Settings.Shortcut_Override_Vectors.Vector
      is
         Found : Files.Settings.Shortcut_Override_Vectors.Vector;
      begin
         for Override of Overrides loop
            if Override.Command = Command then
               Found.Append (Override);
            end if;
         end loop;
         return Found;
      end Entries_Of;

      --  The pane's own unsaved edit of Id: what the draft holds for it
      --  differs from what was in force before, and the outside change
      --  left it alone (else the merge took the outside binding).
      function Edited (Id : Command_Id) return Boolean is
         Command : constant Unbounded_String := To_Unbounded_String (Identifier (Id));
      begin
         return Entries_Of (Draft, Command) /= Entries_Of (Before, Command)
           and then Entries_Of (Before, Command) = Entries_Of (After, Command);
      end Edited;

      Map      : Keymap := Keymap_Of (After);
      Own      : constant Keymap := Keymap_Of (Draft);
      Asked    : Command_Set := [others => False];
      Chords   : Command_Chords := [others => (others => <>)];
      In_Force : Command_Chords := [others => (others => <>)];
      Refused  : Command_Set;
   begin
      for Id in Registered_Command_Id loop
         if Edited (Id) then
            Asked (Id)    := True;
            Chords (Id)   := Shortcut_For (Own, Id);
            In_Force (Id) := Shortcut_For (Map, Id);
         end if;
      end loop;
      Bind_Together (Map, Asked, Chords, In_Force, Refused);
      Clash := (for some Id in Registered_Command_Id => Refused (Id));
      if Keymap_Of (Merged) /= Map then
         Merged := Overrides_Of (Map);
      end if;
   end Rebind_Edits;

end Files.Commands.Keymap_Settings;
