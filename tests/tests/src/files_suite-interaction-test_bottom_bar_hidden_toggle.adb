with Files.Item_Lists;
with Files.Input_Actions;
with Files_Suite.Support.Disk;
separate (Files_Suite.Interaction)
   --  Item 8/9: the bottom-bar status area reports the hidden (dot-file) count
   --  and doubles as a clickable Show_Hidden_Files toggle. Derive the click
   --  coordinate from the real bottom-bar accessibility node (rule a/b) and
   --  route it through the full Translate_Click -> Apply_Input_Action pipeline
   --  (rule d), asserting semantic outcomes only (rule c).
   procedure Test_Bottom_Bar_Hidden_Toggle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "hidden-toggle.conf");

      function Items_With_Hidden return Files.Items.Item_Vectors.Vector is
         Items : Files.Items.Item_Vectors.Vector;
      begin
         Items.Append
           (Files.Item_Lists.Make_Item
              (Files_Suite.Support.Disk.Root, "Alpha.txt", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append
           (Files.Item_Lists.Make_Item
              (Files_Suite.Support.Disk.Root, ".hidden_one", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append
           (Files.Item_Lists.Make_Item
              (Files_Suite.Support.Disk.Root, ".hidden_two", Files.Types.Regular_File_Item, "text/plain"));
         return Items;
      end Items_With_Hidden;

      Model    : Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Snapshot : Files.Rendering.View_Snapshot;
      Frame    : Files.Rendering.Frame_Commands;
      Action   : Files.Input_Actions.Input_Action;
      Toggle_Name : constant String :=
        Files.Localization.Text (Files.Commands.Name_Key (Files.Commands.Toggle_Hidden_Files_Command));
      X, Y     : Natural := 0;
      Found    : Boolean := False;
      Before   : Boolean;
      Listing     : Natural;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Files.Model.Initialize
        (Model,
         Directory_Path    => Files_Suite.Support.Disk.Root,
         Items             => Items_With_Hidden,
         Home_Path         => "/home/test");

      --  The model query reports the two dot-files, and the snapshot carries it
      --  to the renderer.
      Files_Suite.Support.Assert_Equal
        (Files.Model.Hidden_Item_Count (Model),
         2,
         "the model counts both hidden dot-files");

      Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Snapshot.Hidden_Count,
         2,
         "the snapshot surfaces the hidden count for the bottom bar");

      Frame := Files.Rendering.Build_Frame_Commands (Snapshot, Window_W, Window_H, Line);

      --  Derive the click coordinate from the real bottom-bar control node.
      for Node of Frame.Accessibility loop
         if Node.Role = Guikit.Draw.Role_Button
           and then Ada.Strings.Unbounded.To_String (Node.Name) = Toggle_Name
         then
            X := Node.X + Node.Width / 2;
            Y := Node.Y + Node.Height / 2;
            Found := True;
         end if;
      end loop;
      Assert (Found, "the bottom-bar hidden-count control is exposed as an accessible button");

      Action :=
        Files.Events.Translate_Click
          (Snapshot, Frame, X, Y, Window_W, Window_H, Line_Height => Line);
      Assert
        (Action.Kind = Files.Input_Actions.Command_Input_Action
           and then Action.Command = Files.Commands.Toggle_Hidden_Files_Command,
         "the hidden-count region translates to the Toggle_Hidden_Files command");

      --  The toolbar's create button makes a file, and with Shift a folder.
      declare
         Create_Name : constant String :=
           Files.Localization.Text (Files.Commands.Name_Key (Files.Commands.Create_File_Command));
         Create_X, Create_Y : Natural := 0;
         Create_Found : Boolean := False;
         Shifted : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
         Plain, With_Shift : Files.Input_Actions.Input_Action;
      begin
         for Node of Frame.Accessibility loop
            if Node.Role = Guikit.Draw.Role_Button
              and then Ada.Strings.Unbounded.To_String (Node.Name) = Create_Name
            then
               Create_X := Node.X + Node.Width / 2;
               Create_Y := Node.Y + Node.Height / 2;
               Create_Found := True;
            end if;
         end loop;
         Assert (Create_Found, "the toolbar's create button is an accessible button");
         Shifted (Guikit.Input.Shift_Key) := True;
         Plain := Files.Events.Translate_Click
           (Snapshot, Frame, Create_X, Create_Y, Window_W, Window_H, Line_Height => Line);
         With_Shift := Files.Events.Translate_Click
           (Snapshot, Frame, Create_X, Create_Y, Window_W, Window_H, Modifiers => Shifted, Line_Height => Line);
         Assert (Plain.Kind = Files.Input_Actions.Command_Input_Action
                 and then Plain.Command = Files.Commands.Create_File_Command,
                 "a click on the create button creates a file");
         Assert (With_Shift.Kind = Files.Input_Actions.Command_Input_Action
                 and then With_Shift.Command = Files.Commands.New_Folder_Command,
                 "with Shift held it creates a folder");
      end;

      Before := Settings.Show_Hidden_Files;
      Listing := Files.Model.Listing_Revision (Model);
      Files.Interaction.Apply_Input_Action
        (Model             => Model,
         Settings          => Settings,
         Settings_Path     => Path,
         Action            => Action,
         Modifiers         => Guikit.Input.No_Modifiers,
         Result            => Result);

      Assert (Settings.Show_Hidden_Files /= Before, "clicking the hidden count flips Show_Hidden_Files");
      Assert (Result.Settings_Changed, "the hidden-count click reports a settings change");
      Assert
        (Files.Model.Listing_Revision (Model) /= Listing, "the hidden-count click reloads the directory");
      Assert (Ada.Directories.Exists (Path), "the hidden-count click persists the settings file");
   end Test_Bottom_Bar_Hidden_Toggle;
