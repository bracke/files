with Files.Commands.Context_Menus;
with Files.Rendering.Layouts.Menus;
with Files.Preference_Types;
with Files.Rendering.Layouts;
separate (Files_Suite.Rendering)
   procedure Test_Context_Menu_Separators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;

      Snapshot : View_Snapshot := Sample_Snapshot (6, Files.Preference_Types.Small_Icons);

      --  The full set of real commands the item menu must still offer, in any
      --  order, regardless of the separators woven between the groups.
      Expected : constant array (1 .. 24) of Files.Commands.Command_Id :=
        [Files.Commands.Open_Selected_Items_Command,
         Files.Commands.Open_With_Command,
         Files.Commands.Run_Own_Command,
         Files.Commands.Open_Containing_Folder_Command,
         Files.Commands.Toggle_Favorite_Command,
         Files.Commands.Set_Color_Label_Command,
         Files.Commands.Edit_Note_Command,
         Files.Commands.Copy_Selected_Items_Command,
         Files.Commands.Cut_Selected_Items_Command,
         Files.Commands.Copy_Path_Command,
         Files.Commands.Copy_To_Command,
         Files.Commands.Move_To_Command,
         Files.Commands.Duplicate_Selected_Command,
         Files.Commands.Compress_Zip_Command,
         Files.Commands.Compress_7z_Command,
         Files.Commands.Compress_Zstandard_Command,
         Files.Commands.Compress_Protected_Command,
         Files.Commands.Encrypt_Selected_Command,
         Files.Commands.Add_To_Archive_Command,
         Files.Commands.Extract_Archive_Command,
         Files.Commands.Create_Symlink_Command,
         Files.Commands.Create_Hardlink_Command,
         Files.Commands.Rename_Selected_Items_Command,
         Files.Commands.Delete_Selected_Items_Command];
   begin
      --  Search results: the one listing whose item menu has every row.
      Snapshot.Search_Results_Active := True;
      Snapshot.Context_Menu_Open := True;
      Snapshot.Context_Menu_Target := Files.UI_Types.Context_Menu_Item;
      Snapshot.Context_Menu_X := 100;
      Snapshot.Context_Menu_Y := 100;

      declare
         Menu : constant Context_Menu_Layout :=
           Calculate_Context_Menu_Layout (Snapshot, 1000, 800, 20);
         Separator_Count : Natural := 0;
         Command_Count   : Natural := 0;
      begin
         Assert (Menu.Visible, "the item context menu is visible");
         Assert (Menu.Row_Count <= Files.Commands.Context_Menus.Max_Context_Menu_Rows,
                 "the menu fits its fixed row array");
         Assert
           (Menu.Separator_Height > 0 and then Menu.Separator_Height < Menu.Row_Height,
            "separator rows are shorter than command rows");

         --  Every real command still appears exactly once on a command row.
         for Command of Expected loop
            declare
               Seen : Natural := 0;
            begin
               for Row in 1 .. Menu.Row_Count loop
                  if Menu.Rows (Row).Kind = Files.Commands.Context_Menus.Menu_Command
                    and then Menu.Rows (Row).Command = Command
                  then
                     Seen := Seen + 1;
                  end if;
               end loop;
               Files_Suite.Support.Assert_Equal (Seen, 1, "each grouped command appears exactly once");
            end;
         end loop;

         for Row in 1 .. Menu.Row_Count loop
            if Menu.Rows (Row).Kind = Files.Commands.Context_Menus.Menu_Separator then
               Separator_Count := Separator_Count + 1;
               --  A separator carries no command and is not selectable.
               Files_Suite.Support.Assert_Equal
                 (Menu.Rows (Row).Command,
                  Files.Commands.No_Command,
                  "a separator row carries no command");
               declare
                  Probe_X : constant Natural := Menu.X + Menu.Width / 2;
                  Probe_Y : constant Natural :=
                    Files.Rendering.Layouts.Menus.Context_Menu_Row_Top (Menu, Row) + Menu.Separator_Height / 2;
               begin
                  Files_Suite.Support.Assert_Equal
                    (Files.Rendering.Hit.Context_Menu_Row_At (Menu, Probe_X, Probe_Y),
                     0,
                     "a hit test on a separator selects no row");
               end;
            else
               Command_Count := Command_Count + 1;
               --  A real command row hit-tests back to its own index.
               declare
                  Probe_X : constant Natural := Menu.X + Menu.Width / 2;
                  Probe_Y : constant Natural :=
                    Files.Rendering.Layouts.Menus.Context_Menu_Row_Top (Menu, Row) + Menu.Row_Height / 2;
               begin
                  Files_Suite.Support.Assert_Equal
                    (Files.Rendering.Hit.Context_Menu_Row_At (Menu, Probe_X, Probe_Y),
                     Row,
                     "a hit test on a command row returns that row");
               end;
            end if;
         end loop;

         Files_Suite.Support.Assert_Equal

           (Command_Count,

            Expected'Length,

            "all real commands are laid out");
         Files_Suite.Support.Assert_Equal (Separator_Count, 5, "five separators divide the six command groups");

         declare
            Clipped : Context_Menu_Layout := Menu;
            Probe_X : constant Natural := Menu.X + Menu.Width / 2;
            Probe_Y : constant Natural := Menu.Y + Menu.Padding;
         begin
            --  Model the renderer clipping the panel before its first row. The
            --  hit test must honor the declared surface, not the latent rows.
            Clipped.Height := Menu.Padding;
            Files_Suite.Support.Assert_Equal
              (Files.Rendering.Hit.Context_Menu_Row_At (Clipped, Probe_X, Probe_Y),
               0,
               "a row outside the declared context-menu height is not clickable");
         end;
      end;

      --  The complete item menu must remain on-screen and mouse-reachable at
      --  the compact live-smoke height.  It uses two columns, split at a group
      --  boundary, rather than clipping its lower commands.
      declare
         Menu : constant Context_Menu_Layout :=
           Calculate_Context_Menu_Layout (Snapshot, 480, 360, 20);
      begin
         Files_Suite.Support.Assert_Equal (Menu.Column_Count, 2, "the compact item menu uses two columns");
         Assert (Menu.Height <= 360, "the compact item menu stays within the window height");
         Assert
           (Menu.Column_Break_Row > 0 and then Menu.Column_Break_Row < Menu.Row_Count,
            "the compact item menu splits between two non-empty columns");

         for Row in 1 .. Menu.Row_Count loop
            if Menu.Rows (Row).Kind = Files.Commands.Context_Menus.Menu_Command then
               declare
                  Probe_X : constant Natural :=
                    Files.Rendering.Layouts.Menus.Context_Menu_Row_Left (Menu, Row)
                    + Files.Rendering.Layouts.Menus.Context_Menu_Row_Width (Menu, Row) / 2;
                  Probe_Y : constant Natural :=
                    Files.Rendering.Layouts.Menus.Context_Menu_Row_Top (Menu, Row) + Menu.Row_Height / 2;
               begin
                  Files_Suite.Support.Assert_Equal
                    (Files.Rendering.Hit.Context_Menu_Row_At (Menu, Probe_X, Probe_Y),
                     Row,
                     "every compact-menu command hit-tests in its displayed column");
               end;
            end if;
         end loop;
      end;

      --  A screen reader is told the menu is the context menu, not the
      --  command palette.
      declare
         Frame : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         Named : Boolean := False;
      begin
         for Node of Frame.Accessibility loop
            if Node.Role = Guikit.Draw.Role_List
              and then To_String (Node.Name) = Files.Localization.Text ("accessibility.context_menu")
            then
               Named := True;
            end if;
            Assert
              (To_String (Node.Name) /= Files.Localization.Text ("command.palette.open"),
               "no node of the context menu frame is named after the command palette");
         end loop;
         Assert (Named, "the context menu's list is named the context menu");
      end;

      --  A command with a keyboard shortcut shows it on its row, after the
      --  label, and the menu is wide enough for both.
      declare
         Frame : constant Frame_Commands := Build_Frame_Commands (Snapshot, 1000, 800, 20);
         Menu  : constant Context_Menu_Layout := Calculate_Context_Menu_Layout (Snapshot, 1000, 800, 20);
         Keys  : constant String :=
           Files.Commands.Shortcut_Display_Text
             (Files.Commands.Shortcut_For (Files.Commands.Copy_Selected_Items_Command));
         Name  : constant String :=
           Files.Localization.Text (Files.Commands.Name_Key (Files.Commands.Copy_Selected_Items_Command));
         Label_X, Label_Y, Keys_X, Keys_Y, Keys_End : Natural := 0;
      begin
         Assert (Keys /= "", "copying has a shortcut to show");
         for Text of Frame.Overlay_Text loop
            if To_String (Text.Text) = Name then
               Label_X := Text.X;
               Label_Y := Text.Y;
            elsif To_String (Text.Text) = Keys then
               Keys_X := Text.X;
               Keys_Y := Text.Y;
               Keys_End := Text.X + Text.Width;
            end if;
         end loop;
         Assert (Label_X > 0, "the copy row has its whole name: " & Name);
         Assert (Keys_X > Label_X and then Keys_Y = Label_Y, "its shortcut stands after the name on the same line");
         Assert (Keys_End <= Menu.X + Menu.Width, "and inside the menu");
      end;

      --  In a folder's own listing an item is already in its containing
      --  folder, so the menu does not offer to open it.
      Snapshot.Search_Results_Active := False;
      declare
         Menu : constant Context_Menu_Layout := Calculate_Context_Menu_Layout (Snapshot, 1000, 800, 20);
      begin
         Assert
           ((for all Row in 1 .. Menu.Row_Count =>
               Menu.Rows (Row).Command /= Files.Commands.Open_Containing_Folder_Command),
            "a folder's own listing does not offer Open Containing Folder");
         Snapshot.In_Recent_View := True;
         Assert
           ((for some Row in 1 .. Calculate_Context_Menu_Layout (Snapshot, 1000, 800, 20).Row_Count =>
               Calculate_Context_Menu_Layout (Snapshot, 1000, 800, 20).Rows (Row).Command
               = Files.Commands.Open_Containing_Folder_Command),
            "the Recent view offers it");
      end;
   end Test_Context_Menu_Separators;
