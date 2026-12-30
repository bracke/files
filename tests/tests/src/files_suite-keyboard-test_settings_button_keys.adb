with Files.Model.Settings_Pane;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  A settings row of buttons answers the keyboard as a click does: Enter
   --  presses the button under the focus ring. Space flips a toggle, then
   --  Enter on the Reset button puts it back.
   procedure Test_Settings_Button_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Path     : constant String :=
        Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "buttons.conf");
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      procedure Press (Key : Guikit.Input.Key_Code) is
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => Path,
            Key => Key, Modifiers => Guikit.Input.No_Modifiers, Result => Result);
      end Press;

      --  Focus the field Key, looking through each section; True when found.
      function Reach (Key : String) return Boolean is
         Ways : constant array (1 .. 2) of Guikit.Input.Key_Code := [Guikit.Input.Key_Down, Guikit.Input.Key_Up];
      begin
         for Section in 1 .. Files.Model.Settings_Pane.Section_Count (Model) loop
            Files.Model.Settings_Pane.Set_Active_Section (Model, Section);
            for Way of Ways loop
               for Step in 1 .. 400 loop
                  if Files.Model.Settings_Pane.Focused_Key (Model) = Key then
                     return True;
                  end if;
                  Press (Way);
               end loop;
            end loop;
         end loop;
         return False;
      end Reach;

      Toggle_Key  : Unbounded_String;
      Was         : Unbounded_String;
      Open_Result : Files.Interaction.Interaction_Result;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Files.Interaction.Handle_Key
        (Model => Model, Settings => Settings, Settings_Path => Path,
         Key => Guikit.Input.Key_Comma, Modifiers => Ctrl, Result => Open_Result);
      Assert (Files.Model.Settings_Pane.Is_Open (Model), "Ctrl+Comma opens the settings");

      --  The first toggle, flipped with Space.
      for Step in 1 .. 400 loop
         exit when Files.Model.Settings_Pane.Focused_Kind (Model) = Guikit.Settings_Panel.Toggle;
         Press (Guikit.Input.Key_Down);
      end loop;
      Assert (Files.Model.Settings_Pane.Focused_Kind (Model) = Guikit.Settings_Panel.Toggle, "a toggle is reached");
      Toggle_Key := To_Unbounded_String (Files.Model.Settings_Pane.Focused_Key (Model));
      Was := To_Unbounded_String (Files.Model.Settings_Pane.Focused_Value (Model));
      Press (Guikit.Input.Key_Space);
      Assert (Files.Model.Settings_Pane.Focused_Value (Model) /= To_String (Was), "Space flips the toggle");

      --  Enter on Reset presses it.
      Assert (Reach ("form.actions"), "the Reset button is reached");
      Assert (Files.Model.Settings_Pane.Focused_Kind (Model) = Guikit.Settings_Panel.Buttons, "Reset is a button");
      Press (Guikit.Input.Key_Return);
      Assert (Reach (To_String (Toggle_Key)), "the toggle is reached again");
      Assert (Files.Model.Settings_Pane.Focused_Value (Model) = To_String (Was),
              "Enter on Reset put the toggle back");
   end Test_Settings_Button_Keys;
