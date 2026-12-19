with Files.Item_Lists;
with Files.Commands.Context_Menus;
with Files.Items;
with Files.Commands.Status;
with Files.Model.Context_Menu;
separate (Files_Suite.Commands)
   procedure Test_Context_Menu_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Items    : Files.Items.Item_Vectors.Vector;
      Model    : Files.Model.Window_Model;
      Result   : Files.Controller.Controller_Result;
      pragma Unreferenced (Result);
      Shift    : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
   begin
      Reset_Root;
      Items.Append (Files.Item_Lists.Make_Item (Root, "a.txt", Files.Types.Regular_File_Item, "text/plain"));
      Files.Model.Initialize (Model, Root, Items, Root);

      --  The Menu key opens the context menu; Escape closes it again.
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Menu);
      Assert (Files.Model.Context_Menu.Is_Open (Model), "the Menu key opens the context menu");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Escape);
      Assert (not Files.Model.Context_Menu.Is_Open (Model), "Escape closes the context menu");

      --  Shift+F10 opens the context menu (empty-area, since nothing is selected).
      Shift (Guikit.Input.Shift_Key) := True;
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_F10, Shift);
      Assert (Files.Model.Context_Menu.Is_Open (Model), "Shift+F10 opens the context menu");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Context_Menu.Highlight (Model),
         0,
         "the menu opens with no row highlighted");

      --  Arrowing down lands only on enabled command rows, skipping separators and
      --  disabled entries, and always moves forward.
      declare
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.Model.Context_Menu.Target_Of (Model), Listed_Elsewhere => False);
         Previous : Natural := 0;
      begin
         for Step in 1 .. Files.Commands.Context_Menus.Max_Context_Menu_Rows loop
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
            declare
               Highlight : constant Natural := Files.Model.Context_Menu.Highlight (Model);
            begin
               if Highlight /= Previous then
                  Assert (Highlight > Previous, "Down moves the context-menu highlight forward");
                  Assert
                    (Rows.Rows (Highlight).Kind = Files.Commands.Context_Menus.Menu_Command,
                     "the highlight lands on a command row, never a separator");
                  Assert
                    (Files.Commands.Status.Is_Enabled (Rows.Rows (Highlight).Command, Model),
                     "the highlight lands only on an enabled command");
                  Previous := Highlight;
               end if;
            end;
         end loop;
         Assert (Previous > 0, "at least one command row is reachable by keyboard");

         --  Down stopped on the last enabled command; Home jumps to the
         --  first, End back to the last, and Up steps back over separators
         --  and disabled rows to the enabled command before.
         declare
            Last  : constant Natural := Previous;
            First : Natural := 0;
         begin
            for Index in 1 .. Rows.Count loop
               if Rows.Rows (Index).Kind = Files.Commands.Context_Menus.Menu_Command
                 and then Files.Commands.Status.Is_Enabled (Rows.Rows (Index).Command, Model)
               then
                  First := Index;
                  exit;
               end if;
            end loop;
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Home);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Context_Menu.Highlight (Model), First, "Home highlights the first enabled command");
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Context_Menu.Highlight (Model), First, "Up at the first enabled command stays there");
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_End);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Context_Menu.Highlight (Model), Last, "End highlights the last enabled command");
            Assert (First /= Last, "the menu offers more than one enabled command to step between");
            begin
               Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up);
               declare
                  Highlight : constant Natural := Files.Model.Context_Menu.Highlight (Model);
               begin
                  Assert (Highlight < Last
                          and then Rows.Rows (Highlight).Kind = Files.Commands.Context_Menus.Menu_Command
                          and then Files.Commands.Status.Is_Enabled (Rows.Rows (Highlight).Command, Model)
                          and then (for all Index in Highlight + 1 .. Last - 1 =>
                                      Rows.Rows (Index).Kind /= Files.Commands.Context_Menus.Menu_Command
                                      or else not Files.Commands.Status.Is_Enabled
                                                    (Rows.Rows (Index).Command, Model)),
                          "Up steps back to the enabled command before, over separators and disabled rows");
               end;
            end;
         end;
      end;

      --  Escape closes it.
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Escape);
      Assert (not Files.Model.Context_Menu.Is_Open (Model), "Escape closes the context menu");
   end Test_Context_Menu_Keyboard;
