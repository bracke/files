with Files.Item_Lists;
with Files_Suite.Listings;
with Files.Preference_Types;
with Files.Rendering.Testing;
with Files.Operation_Results;
with Files.Rendering.Layouts;
with Files.Model.Creation;
with Files.Model.Jobs;
with Files.Operations.Editing;
separate (Files_Suite.Refresh)
   --  The window scrolled the selection into view only after a key moved
   --  it. A selection set by name -- a reload that names its item (a new or
   --  renamed one), Open Containing Folder -- stayed wherever it was, often
   --  out of view. Such a selection is now marked, and the window reveals it
   --  after the step that set it with the same scroll a key gets. A reload
   --  that names its item by path (a rename in a window) marks it the same
   --  way, and makes it the range anchor.
   procedure Test_Named_Selection_Revealed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Items    : Files.Items.Item_Vectors.Vector;
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
      Selected : Boolean;
      pragma Unreferenced (Step);
   begin
      Reset_Root;
      for Index in 1 .. 60 loop
         Items.Append
           (Files.Item_Lists.Make_Item (Root, "f" & Index'Image, Files.Types.Regular_File_Item, "text/plain"));
      end loop;
      Files.Model.Initialize (Model, Root, Items, Root);
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      Assert (not Files.Model.Reveal_Is_Pending (Model), "a new view has nothing to reveal");
      Files.Model.Selection.Select_Visible (Model, 2);
      Assert (not Files.Model.Reveal_Is_Pending (Model), "a click's selection is where the user pointed");
      Selected := Files.Model.Selection.Select_By_Name (Model, "f 55");
      Assert (Selected and then Files.Model.Reveal_Is_Pending (Model), "a selection by name waits to be revealed");
      declare
         Snapshot : Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Width => 1000, Height => 600, Line_Height => 20);
         Lines    : constant Natural :=
           Files.Rendering.Layouts.Scroll_Lines_Revealing
             (Snapshot, Layout, 20, Files.Model.Selection.Selected_Index (Model));
      begin
         Assert (Lines > 0, "revealing the far item scrolls the view");
         Files.Model.Set_Main_View_Scroll_Lines (Model, Lines);
         Files.Model.Clear_Reveal (Model);
         Snapshot.Main_View_Scroll_Lines := Lines;
         Files_Suite.Support.Assert_Equal
           (Files.Rendering.Layouts.Scroll_Lines_Revealing
              (Snapshot, Layout, 20, Files.Model.Selection.Selected_Index (Model)),
            Lines, "once revealed the item is in view");
      end;
      Assert (not Files.Model.Reveal_Is_Pending (Model), "a revealed selection waits no more");
      Selected := Files.Model.Selection.Select_By_Name (Model, "missing");
      Assert (not Selected and then not Files.Model.Reveal_Is_Pending (Model), "a name not found reveals nothing");

      --  A reload that names its item.
      for Index in 1 .. 60 loop
         Write_Binary_File (Join (Root, "f" & Index'Image), "x");
      end loop;
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Clear_Reveal (Model);
      Write_Binary_File (Join (Root, "z new"), "new");
      Step := Files.Refresh.Start (Model, Settings, Force => True, Select_Name => "z new");
      Await_Scheduled_Read (Model, Settings, "named selection revealed");
      Assert
        (To_String (Files.Model.Selection.Selected_Item (Model).Name) = "z new",
         "the reload selects the item it names");
      Assert (Files.Model.Reveal_Is_Pending (Model), "and asks the window to reveal it");

      --  A rename in a window (background transfers on, as the GUI always
      --  runs): its reload selects the renamed item by its path, which is
      --  revealed too, and range selection grows from it.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Assert (Files.Model.Selection.Select_By_Name (Model, "f 1"), "the item to rename is selected");
      Files.Model.Clear_Reveal (Model);
      Files.Model.Rename.Toggle (Model);
      Files.Model.Rename.Set_Text (Model, "zz renamed");
      Step := Files.Operations.Editing.Commit_Rename (Model, Settings);
      Await_Scheduled_Read (Model, Settings, "named selection revealed");
      Files_Suite.Support.Assert_Equal
        (To_String (Files.Model.Selection.Selected_Item (Model).Full_Path), Join (Root, "zz renamed"),
         "the reload selects the renamed item by its path");
      Assert (Files.Model.Visible_Index_Of (Model, Join (Root, "zz renamed")) > 40,
              "which sorts far below where it was");
      Assert (Files.Model.Reveal_Is_Pending (Model), "and asks the window to reveal it");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Range_Anchor (Model),
         Files.Model.Visible_Index_Of (Model, Join (Root, "zz renamed")),
         "a range selection grows from it");

      --  A new item being named (the toolbar's +): its row is the last one,
      --  far below the window in this folder, and is revealed the same way.
      Files.Model.Clear_Reveal (Model);
      Files.Model.Set_Main_View_Scroll_Lines (Model, 0);
      Files.Model.Creation.Begin_Create_File (Model, "untitled.txt", Files.Settings.Classification_Of (Settings));
      Assert (Files.Model.Reveal_Is_Pending (Model), "a new item being named waits to be revealed");
      declare
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
         Layout   : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Width => 1000, Height => 300, Line_Height => 20);
      begin
         Assert
           (Files.Rendering.Layouts.Scroll_Lines_Revealing
              (Snapshot, Layout, 20, Files.Model.Selection.Selected_Index (Model)) > 0,
            "and revealing it scrolls a long folder down to it: row"
            & Files.Model.Selection.Selected_Index (Model)'Image & " of" & Snapshot.Items.Length'Image);
      end;
      Reset_Root;
   end Test_Named_Selection_Revealed;
