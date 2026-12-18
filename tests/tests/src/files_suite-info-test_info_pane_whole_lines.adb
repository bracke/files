with Files.Model.Info_Pane;
with Files_Suite.Listings;
with Files.Rendering.Layouts;
with Files.Rendering.Testing;
separate (Files_Suite.Info)
   procedure Test_Info_Pane_Whole_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Snapshot : Files.Rendering.View_Snapshot;
      Line     : constant := 20;
      Seen     : Natural := 0;
   begin
      Reset_Root;
      Write_Info_Metadata_Fixtures;
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Select_Name (Model, "meta.txt");
      Files.Model.Info_Pane.Toggle_Info_Pane (Model);
      Files.Refresh.Ensure_Selected_Item_Extra (Model, Show_Hidden => True);
      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);

      --  Windows too short for the pane's rows, at every offset of the cut
      --  within a line: no line may start above the pane's bottom and end
      --  below it, where it would be drawn over the status bar.
      for Height in 260 .. 300 loop
         declare
            Frame  : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands (Snapshot, Width => 1200, Height => Height, Line_Height => Line);
            Pane   : constant Files.Rendering.Layouts.Info_Pane_Layout :=
              Files.Rendering.Layouts.Calculate_Info_Pane_Layout (Snapshot, Frame.Layout, Line);
            Bottom : constant Natural := Pane.Y + Pane.Height;
         begin
            Assert (Pane.Height > 0, "the info pane is open in a short window");
            for Text of Frame.Text loop
               if Text.X >= Pane.X and then Text.Y >= Pane.Y and then Text.Y < Bottom then
                  Seen := Seen + 1;
                  Assert
                    (Text.Y + Line <= Bottom,
                     "an info pane line crosses the pane's bottom at window height" & Height'Image
                     & ": " & To_String (Text.Text));
               end if;
            end loop;
         end;
      end loop;
      Assert (Seen > 0, "the short info pane still shows lines");
   end Test_Info_Pane_Whole_Lines;
