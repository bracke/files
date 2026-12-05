with Files_Suite.Interaction_Support;
with Files.Model.Tree_Panel;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   procedure Test_Tree_Pick_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      CResult  : Files.Controller.Controller_Result;
      Tree_Dir : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "pick-tree");
      Alpha    : constant String := Files_Suite.Support.Disk.Join (Tree_Dir, "alpha");
      Beta     : constant String := Files_Suite.Support.Disk.Join (Tree_Dir, "beta");
      A1       : constant String := Files_Suite.Support.Disk.Join (Alpha, "a1");
      Src_File : constant String := Files_Suite.Support.Disk.Join (Tree_Dir, "src.txt");
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Seeds    : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      Sources  : Files.Types.String_Vectors.Vector;
      Rows     : Files.Folder_Tree.Visible_Row_Vectors.Vector;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Beta);
      Ada.Directories.Create_Path (A1);
      Files_Suite.Support.Disk.Write_File (Src_File, "x");

      Seeds.Append
        (Files.Folder_Tree.Entry_Seed'
           (Path => To_Unbounded_String (Tree_Dir), Name => To_Unbounded_String ("tree")));
      Files.Model.Tree_Panel.Seed (Model, Seeds);
      Files.Model.Tree_Panel.Open (Model);
      --  Expand the root so alpha and beta are visible rows.
      CResult := Files.Controller.Toggle_Tree_Node (Model, Settings, 1);
      Files_Suite.Support.Assert_Equal
        (CResult.Status,
         Files.Controller.Controller_Command_Executed,
         "expanding the destination tree reports an executed command");

      Sources.Append (To_Unbounded_String (Src_File));
      Files.Model.Tree_Panel.Begin_Pick (Model, Files.Model.Pick_Copy, Sources, "");
      Assert (Files.Model.Tree_Panel.Pick_Is_Active (Model), "the copy-to pick is active");

      --  The first Down lands on the first row; the next moves down one.
      Rows := Files.Model.Tree_Panel.Visible_Rows (Model);
      CResult := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
      Assert
        (CResult.Status = Files.Controller.Controller_Selection_Moved
         and then Files.Model.Tree_Panel.Pick_Target (Model) = To_String (Rows.Element (1).Path),
         "the first arrow highlights the first tree row");
      CResult := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
      Assert
        (CResult.Status = Files.Controller.Controller_Selection_Moved
         and then Files.Model.Tree_Panel.Pick_Target (Model) = To_String (Rows.Element (2).Path),
         "Down moves the highlight to the next row");
      CResult :=
        Files.Controller.Testing.Handle_Key
          (Model, Settings, Guikit.Input.Key_Down, Tree_Page_Rows => 2);
      Files_Suite.Support.Assert_Equal
        (CResult.Status, Files.Controller.Controller_Selection_Moved,
         "keyboard tree navigation reveals a highlight that crosses the viewport edge (status)");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Tree_Panel.Pick_Target (Model), To_String (Rows.Element (3).Path),
         "keyboard tree navigation reveals a highlight that crosses the viewport edge (target)");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Tree_Panel.Scroll_Rows (Model), 1,
         "keyboard tree navigation reveals a highlight that crosses the viewport edge (scroll rows)");

      --  Right on the alpha folder (which has a child) expands it; Left collapses.
      Files.Model.Tree_Panel.Set_Pick_Target (Model, Alpha);
      declare
         Before : constant Natural := Natural (Files.Model.Tree_Panel.Visible_Rows (Model).Length);
      begin
         CResult := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Right);
         Assert
           (CResult.Status = Files.Controller.Controller_Command_Executed
            and then Natural (Files.Model.Tree_Panel.Visible_Rows (Model).Length) > Before,
            "Right expands the highlighted folder");

         --  Select alpha's child, then collapse alpha through the independent
         --  disclosure-triangle path. The now-hidden child must not remain the
         --  destination that Choose would silently use.
         CResult := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Right);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Tree_Panel.Pick_Target (Model),
            A1,
            "Right on an expanded destination enters its first child");
         declare
            Expanded_Rows : constant Files.Folder_Tree.Visible_Row_Vectors.Vector :=
              Files.Model.Tree_Panel.Visible_Rows (Model);
            Alpha_Node : Natural := 0;
         begin
            for Row of Expanded_Rows loop
               if To_String (Row.Path) = Alpha then
                  Alpha_Node := Row.Node_Index;
               end if;
            end loop;
            Assert (Alpha_Node /= 0, "the expanded picker still exposes alpha");
            CResult :=
              Files.Controller.Toggle_Tree_Node (Model, Settings, Alpha_Node);
         end;
         Files_Suite.Support.Assert_Equal
           (CResult.Status, Files.Controller.Controller_Command_Executed,
            "collapsing an ancestor retargets a hidden destination to that ancestor (status)");
         Files_Suite.Support.Assert_Equal
           (Natural (Files.Model.Tree_Panel.Visible_Rows (Model).Length), Before,
            "collapsing an ancestor retargets a hidden destination to that ancestor (visible rows)");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Tree_Panel.Pick_Target (Model), Alpha,
            "collapsing an ancestor retargets a hidden destination to that ancestor (target)");
      end;

      --  Enter confirms the pick: copy the source into the highlighted folder
      --  (alpha). The sidebar was open before the pick, so it stays open.
      Files.Model.Tree_Panel.Set_Pick_Target (Model, Alpha);
      Files.Interaction.Handle_Key
        (Model, Settings, "", Guikit.Input.Key_Return, Guikit.Input.No_Modifiers, Result);
      Assert (not Files.Model.Tree_Panel.Pick_Is_Active (Model) and then Files.Model.Tree_Panel.Is_Open (Model),
              "Enter ends the pick and keeps the sidebar that was open before it");
      Files_Suite.Support.Assert_Equal
        (Result.Status, Files.Controller.Controller_Command_Executed, "Enter reports the copy it started");
      Files_Suite.Interaction_Support.Finish_Helper (Model, Settings, "the copy the pick started");
      Assert
        (Ada.Directories.Exists (Files_Suite.Support.Disk.Join (Alpha, "src.txt")),
         "Enter copies the source into the highlighted destination");
   end Test_Tree_Pick_Keyboard;
