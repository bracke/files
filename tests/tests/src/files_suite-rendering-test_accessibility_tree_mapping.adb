with Files.Preference_Types;
with Guikit.Accessibility;
separate (Files_Suite.Rendering)
   procedure Test_Accessibility_Tree_Mapping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snapshot : View_Snapshot := Sample_Snapshot (4, Files.Preference_Types.Small_Icons);
      Frame    : Frame_Commands;
      Tree     : A11y.Hosts.Tree;
      Roots    : Natural := 0;
      Focused  : Natural := 0;
   begin
      for Index in 1 .. 2 loop
         declare
            Item : Item_Snapshot := Snapshot.Items.Element (Index);
         begin
            Item.Selected := True;
            Snapshot.Items.Replace_Element (Index, Item);
         end;
      end loop;
      Snapshot.Selected_Count := 2;
      Snapshot.Primary_Selected_Visible_Index := 2;
      Frame := Build_Frame_Commands
        (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
      Tree := Guikit.Accessibility.Tree_Of (Frame.Accessibility);

      Assert
        (not Tree.Nodes.Is_Empty,
         "the frame's accessibility nodes map to a non-empty accessibility tree");
      for Index in Tree.Nodes.First_Index .. Tree.Nodes.Last_Index loop
         --  A well-formed tree: every parent index is 0 (a root) or points at a
         --  real node in the tree.
         Assert
           (Tree.Nodes (Index).Parent <= Natural (Tree.Nodes.Length),
            "every node's parent index is within the tree");
         if Tree.Nodes (Index).Parent = 0 then
            Roots := Roots + 1;
         end if;
         if Tree.Nodes (Index).States (A11y.States.Focused) then
            Focused := Focused + 1;
         end if;
      end loop;
      Files_Suite.Support.Assert_Equal (Roots, 1, "the window is the tree's one root");
      Files_Suite.Support.Assert_Equal (Focused, 1, "multi-selection exports exactly one primary keyboard-focus node");
      Assert (Tree.Focused /= 0 and then Tree.Nodes (Tree.Focused).States (A11y.States.Focused),
              "the focused node is the tree's focus");

      --  The host needs the first tree before it can register its native
      --  application root. Publication must therefore run even while Available
      --  is initially False; hosts without a live service use the validating
      --  fallback and still report a successful semantic publication.
      Guikit.Accessibility.Session.Start;
      Guikit.Accessibility.Session.Start;
      Guikit.Accessibility.Session.Publish
        (Guikit.Accessibility.Window_Id (Files.Application.New_Window_Key), Frame.Accessibility);
      Assert
        (A11y.Hosts.Last_Publish_Status = A11y.Results.Success,
         "the frame reaches the native provider or its validating fallback: "
         & A11y.Results.Status_Code'Image (A11y.Hosts.Last_Publish_Status));
      Assert
        (A11y.Hosts.Last_Published_Event_Count > 0,
         "accessibility publication delivers semantic events");
      Assert
        (A11y.Hosts.Last_Publish_Backend_Name'Length > 0,
         "accessibility publication records the backend that consumed the frame");
      Guikit.Accessibility.Session.Stop;
      Guikit.Accessibility.Session.Stop;
      Assert
        (not Guikit.Accessibility.Tree_Of (Frame.Accessibility).Nodes.Is_Empty,
         "the frame still maps after the provider lifetime has been started and stopped");
   end Test_Accessibility_Tree_Mapping;
