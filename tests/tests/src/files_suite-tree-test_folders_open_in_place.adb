with Ada.Directories;
with Files.Folder_Size;
with Files.Model.Expansion;
with Files.Model.Listing_Totals;
with Files.Rendering;
with Files.Operation_Results;
with Files.Operations;
with Files.Preference_Types;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   --  Folders open in place in the Details list, as in Dolphin: a folder's
   --  arrow, Right and Left open and close it, its items follow it a level
   --  deeper in the list's sort, a reload lists them again, and leaving the
   --  Details view closes them.
   procedure Test_Folders_Open_In_Place (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files_Suite.Support.Disk;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Top      : constant String := Join (Root, "tree-in-place");
      A        : constant String := Join (Top, "a");
      B        : constant String := Join (A, "b");
      Result   : Files.Controller.Controller_Result;

      function Index_Of (Name : String) return Natural is
        (Files_Suite.Support.Models.Visible_Index_Of (Model, Name));

      function Depth_Of (Name : String) return Natural is
        (Files.Model.Visible_Item (Model, Index_Of (Name)).Depth);

      --  The visible names in order, joined by spaces.
      function Order return String is
         Text : Ada.Strings.Unbounded.Unbounded_String;
      begin
         for Index in 1 .. Files.Model.Visible_Count (Model) loop
            Ada.Strings.Unbounded.Append (Text, Files.Model.Visible_Item (Model, Index).Name);
            if Index < Files.Model.Visible_Count (Model) then
               Ada.Strings.Unbounded.Append (Text, " ");
            end if;
         end loop;
         return Ada.Strings.Unbounded.To_String (Text);
      end Order;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (B);
      Ada.Directories.Create_Path (Join (Top, "d"));
      Write_File (Join (A, "x.txt"));
      Write_File (Join (B, "y.txt"));
      Write_File (Join (Top, "c.txt"));
      Settings.Default_View := Files.Preference_Types.Details;
      declare
         Started : constant Files.Operation_Results.Operation_Result :=
           Files.Operations.Start_At_Folder (Model, Settings, Top, Root);
         pragma Unreferenced (Started);
      begin
         null;
      end;
      Assert (Files.Model.Expansion.Allowed (Model), "the Details view of a folder opens folders in place");
      Files_Suite.Support.Assert_Equal (Order, "a c.txt d", "the folder as listed");

      --  The arrow opens a folder: its items follow it, a level deeper.
      Result := Files.Controller.Toggle_Folder_In_Place (Model, Settings, Index_Of ("a"));
      Files_Suite.Support.Assert_Equal (Order, "a b x.txt c.txt d", "a's items follow it");
      Files_Suite.Support.Assert_Equal (Depth_Of ("x.txt"), 1, "an opened folder's items are a level deeper");
      Assert (Files.Model.Expansion.Is_Expanded (Model, A), "a is open");

      --  Right opens the selected folder; Right again moves into it.
      Files.Model.Selection.Select_Visible (Model, Index_Of ("b"));
      Result := Files.Controller.Testing.Step_In_Tree (Model, Settings, Right => True);
      Files_Suite.Support.Assert_Equal (Order, "a b y.txt x.txt c.txt d", "Right opens b inside a");
      Files_Suite.Support.Assert_Equal (Depth_Of ("y.txt"), 2, "two levels deep");
      Result := Files.Controller.Testing.Step_In_Tree (Model, Settings, Right => True);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), Index_Of ("y.txt"), "Right on an open folder moves into it");

      --  Left on an item moves to its folder; Left on an open folder closes it.
      Result := Files.Controller.Testing.Step_In_Tree (Model, Settings, Right => False);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), Index_Of ("b"), "Left moves to the folder an item is in");
      Result := Files.Controller.Testing.Step_In_Tree (Model, Settings, Right => False);
      Files_Suite.Support.Assert_Equal (Order, "a b x.txt c.txt d", "Left closes the open folder");
      Assert (Files.Model.Selection.Selected_Index (Model) = Index_Of ("b"), "the closed folder stays selected");

      --  A folder selected with what is in it is one item to act on.
      Files.Model.Selection.Select_All_Visible (Model);
      Files_Suite.Support.Assert_Equal
        (Natural (Files.Model.Selection.Selected_Paths (Model).Length), 5, "every row is selected");
      Files_Suite.Support.Assert_Equal
        (Natural (Files.Model.Selection.Outermost_Paths (Model).Length), 3, "a takes b and x.txt along");
      --  The listing's total takes a with what is in it, so not its rows too.
      declare
         Totals   : Files.Settings.Settings_Model := Settings;
         Measured : Files.Folder_Size.Measurement_Vectors.Vector;
         C_Size   : constant Long_Long_Integer := Files.Model.Visible_Item (Model, Index_Of ("c.txt")).Size;
      begin
         Totals.Show_Item_Totals := True;
         Files.Model.Listing_Totals.Retarget (Model, Wanted => True);
         for Path of Files.Types.String_Vectors.Vector'
           [Ada.Strings.Unbounded.To_Unbounded_String (A), Ada.Strings.Unbounded.To_Unbounded_String (B),
            Ada.Strings.Unbounded.To_Unbounded_String (Join (Top, "d"))]
         loop
            Measured.Append
              (Files.Folder_Size.Measurement'
                 (Path   => Path,
                  Result => (Available => True, Total_Bytes => 1_000, others => <>),
                  Listed => Files.Types.Unknown_Time));
         end loop;
         Files.Model.Listing_Totals.Note (Model, Measured);
         Files_Suite.Support.Assert_Equal
           (Files.Rendering.Build_Snapshot (Model, Totals).Listing_Total_Bytes, 2_000 + C_Size,
            "a, d and c.txt, not a's items again");
         Files.Model.Listing_Totals.Retarget (Model, Wanted => False);
      end;
      Files.Model.Selection.Select_Visible (Model, Index_Of ("b"));

      --  A descending sort keeps each folder's items after it, sorted too.
      Files.Model.Apply_Sort (Model, Files.Types.Sort_Name, Ascending => False);
      Files_Suite.Support.Assert_Equal (Order, "d c.txt a x.txt b", "sorted, the items stay under their folder");
      Files.Model.Apply_Sort (Model, Files.Types.Sort_Name, Ascending => True);

      --  A reload lists the open folders again.
      Write_File (Join (A, "z.txt"));
      declare
         Reloaded : constant Files.Operation_Results.Operation_Result := Files.Operations.Reload_View (Model, Settings);
         pragma Unreferenced (Reloaded);
      begin
         null;
      end;
      Files_Suite.Support.Assert_Equal (Order, "a b x.txt z.txt c.txt d", "a file made in an open folder shows");

      --  Closing a folder that holds the selection hands it to the folder.
      Files.Model.Selection.Select_Visible (Model, Index_Of ("x.txt"));
      Result := Files.Controller.Toggle_Folder_In_Place (Model, Settings, Index_Of ("a"));
      Files_Suite.Support.Assert_Equal (Order, "a c.txt d", "the arrow closes a");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), Index_Of ("a"), "the folder takes the selection");

      --  A file has no arrow; icons close every open folder.
      Result := Files.Controller.Toggle_Folder_In_Place (Model, Settings, Index_Of ("c.txt"));
      Assert (Files.Controller."=" (Result.Status, Files.Controller.Controller_Ignored), "a file does not open");
      Result := Files.Controller.Toggle_Folder_In_Place (Model, Settings, Index_Of ("a"));
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Large_Icons);
      Files_Suite.Support.Assert_Equal (Order, "a c.txt d", "icons show the folder's own items");
      Assert (Files.Model.Expansion.Expanded_Paths (Model).Is_Empty, "and no folder is open");
      Assert (not Files.Model.Expansion.Allowed (Model), "nor opens in icons");
   end Test_Folders_Open_In_Place;
