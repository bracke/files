with Ada.Containers.Hashed_Maps;
with Ada.Strings.Unbounded.Hash;
with Files.Text_Case;
with Files.UI_Types;
with Files.Model.Support;

package body Files.Model.Filtering is

   use Files.Model.Support;
   use Ada.Strings.Unbounded;
   use type Files.Filter_Terms.Choices;
   use type Files.Filter_Terms.Search_Place;
   use type Files.Preference_Types.Color_Label;
   use type Files.Text_Case.Path_Folding;
   use type Files.UI_Types.Search_Scope;

   --  How many files and folders a search looks at before running it again
   --  after each operation among its results is too slow.
   Wide_Search : constant := 100_000;

   --  Drop any selected indexes that are no longer visible or valid after the
   --  filter changed.
   --
   --  @param Model Model whose selection is reconciled in place.
   procedure Reconcile_Selection (Model : in out Window_Model) is

      --  Whether the selection entry Item_Index is still a shown row.
      function Still_Shown (Item_Index : Natural) return Boolean is
        (if Item_Index = Temporary_Item_Index then Temporary_Is_Visible (Model)
         else Item_Index in 1 .. Natural (Model.Items.Length) and then Item_Visible_At (Model, Item_Index));

      --  The entries still shown, in their order, gathered in one pass:
      --  deleting each hidden one in place moved the rest of the list
      --  every time, quadratic after a Select All of a large folder.
      Kept : Natural_Vectors.Vector;
   begin
      Touch_Selection (Model);
      if not Model.Selected_Item_Indexes.Is_Empty then
         Kept.Reserve_Capacity (Model.Selected_Item_Indexes.Length);
         for Item_Index of Model.Selected_Item_Indexes loop
            if Still_Shown (Item_Index) then
               Kept.Append (Item_Index);
            end if;
         end loop;
         Model.Selected_Item_Indexes.Move (Kept);
      end if;

      if Model.Selected_Item_Index = Temporary_Item_Index then
         if Temporary_Is_Visible (Model) then
            Add_Selected_Index (Model, Temporary_Item_Index);
            Reconcile_Rename_With_Selection (Model);
            return;
         end if;
      end if;

      if Model.Selected_Item_Index /= 0
        and then Model.Selected_Item_Index /= Temporary_Item_Index
        and then Still_Shown (Model.Selected_Item_Index)
      then
         Add_Selected_Index (Model, Model.Selected_Item_Index);
         Reconcile_Rename_With_Selection (Model);
         return;
      end if;

      Model.Selected_Item_Index := 0;
      if not Model.Selected_Item_Indexes.Is_Empty then
         Model.Selected_Item_Index := Model.Selected_Item_Indexes.Element (Model.Selected_Item_Indexes.First_Index);
         Reconcile_Rename_With_Selection (Model);
         return;
      end if;

      --  The first shown item, the lowest index the map holds.
      if Visible_To_Item_Index (Model, 1) /= 0 then
         Model.Selected_Item_Index := Visible_To_Item_Index (Model, 1);
         Add_Selected_Index (Model, Model.Selected_Item_Index);
         Reconcile_Rename_With_Selection (Model);
         return;
      end if;
      Reconcile_Rename_With_Selection (Model);
   end Reconcile_Selection;

   function Query (Model : Window_Model) return String is
     (Files.Filter_Terms.Composed
        (Model.Search_Choices, To_String (Model.Filter.Text), To_String (Model.Home_Path_Value)));

   function Asks_Nothing (Model : Window_Model) return Boolean is
     (Files.Filter_Terms.Is_Empty (Model.Filter_Terms_Value));

   --  Whether the query looks further than the shown folder: chosen so in the
   --  search bar, or by an in: term.
   function Looks_Further (Model : Window_Model) return Boolean is
     (Search_Scope_Of (Model) /= Files.UI_Types.Filter_Here
      or else Length (Model.Filter_Terms_Value.Root) > 0
      or else Length (Model.Filter_Terms_Value.Within) > 0
      or else Model.Filter_Terms_Value.Duplicates
      or else Model.Filter_Terms_Value.Leftover not in Files.Filter_Terms.No_Leftover);

   function Scope_To_Run (Model : Window_Model) return Files.UI_Types.Search_Scope is
     (if Asks_Nothing (Model) or else not Looks_Further (Model) then Files.UI_Types.Filter_Here
      elsif Model.Search_Choices.In_Contents or else Model.Filter_Terms_Value.Duplicates
      then Files.UI_Types.Search_Contents
      else Files.UI_Types.Search_Names);

   function Has_Bad_Pattern (Model : Window_Model) return Boolean is (Model.Filter_Terms_Value.Bad_Pattern);

   function Can_Clear (Model : Window_Model) return Boolean is
     (Length (Model.Filter.Text) > 0 or else Is_Narrowed (Model));

   function Choices_Of (Model : Window_Model) return Files.Filter_Terms.Choices is (Model.Search_Choices);

   function Is_Narrowed (Model : Window_Model) return Boolean is
     (Model.Search_Choices /= Files.Filter_Terms.Choices'(others => <>));

   --  The scope the choices make: a search in contents reads files wherever
   --  it searches, so only names in the shown folder are filtered live.
   function Scope_Of (Choice : Files.Filter_Terms.Choices) return Files.UI_Types.Search_Scope is
     (if Choice.In_Contents then Files.UI_Types.Search_Contents
      elsif Choice.Place = Files.Filter_Terms.This_Folder then Files.UI_Types.Filter_Here
      else Files.UI_Types.Search_Names);

   --  Read again what the text and the choices ask of the folder's items,
   --  and show those that pass. Where to search is the search's alone.
   procedure Follow_Query (Model : in out Window_Model) is
   begin
      Model.Filter_Terms_Value :=
        Files.Filter_Terms.Parse
          (Files.Filter_Terms.Composed
             ((Model.Search_Choices with delta Place => Files.Filter_Terms.This_Folder, In_Contents => False),
              To_String (Model.Filter.Text), To_String (Model.Home_Path_Value)));
      Model.Filter_Label := (others => <>);
      if Model.Search_Results_Active then
         --  Results show every match whatever is typed: only the field
         --  changes, so the rows, the scroll and the selection stand.
         Touch_Header (Model);
         return;
      end if;
      Touch (Model);
      Invalidate_Visible (Model);
      Model.Main_View_Scroll := 0;
      Reconcile_Selection (Model);
   end Follow_Query;

   procedure Set_Filter
     (Model : in out Window_Model;
      Text  : String) is
   begin
      --  No background read depends on the text: a folder's listing is
      --  filtered here, and search results answer the query they were
      --  found for (Search_Query). So the listing revision stays, and a
      --  read under way is not thrown away on every keystroke.
      Model.Filter := (Text => To_Unbounded_String (Text), Cursor => Text'Length, others => <>);
      Follow_Query (Model);
   end Set_Filter;

   procedure Choose (Model : in out Window_Model; Choice : Files.Filter_Terms.Choices) is
   begin
      if Scope_Of (Choice) /= Search_Scope_Of (Model) then
         Touch_Listing (Model);
      end if;
      Model.Search_Choices := Choice;
      Follow_Query (Model);
   end Choose;

   function Label_Asked (Model : Window_Model) return String is (To_String (Model.Filter_Terms_Value.Label));

   function Asks_Kept (Model : Window_Model) return Boolean is
     (Length (Model.Filter_Terms_Value.Label) > 0 or else Length (Model.Filter_Terms_Value.Note) > 0);

   procedure Sync_Label
     (Model    : in out Window_Model;
      Settings : Files.Settings.Settings_Model;
      Label    : Files.Preference_Types.Color_Label)
   is
      Folding : constant Files.Text_Case.Path_Folding := Shown_Folding (Model);
      Asked   : Filter_Label_State renames Model.Filter_Label;
   begin
      if Asked.Known and then Asked.Label = Label and then Asked.Folding = Folding
        and then Files.Settings.Path_References.Same_Labels (Settings, Asked.Labels)
      then
         return;
      end if;
      Asked :=
        (Known   => True,
         Label   => Label,
         Labels  => Files.Settings.Path_References.Path_Labels (Settings),
         Index   => Files.Settings.Path_References.Index_Paths (Settings, Folding),
         Folding => Folding);
      if not Model.Search_Results_Active then
         Touch (Model);
         Invalidate_Visible (Model);
         Reconcile_Selection (Model);
      end if;
   end Sync_Label;

   function Filter_Text
     (Model : Window_Model)
      return String is
     (To_String (Model.Filter.Text));

   procedure Clear_Filter
     (Model : in out Window_Model) is
   begin
      Touch (Model);
      --  Ending search results changes what a background read is for.
      Support.Touch_Listing (Model);
      Support.Reset_Search (Model);
      Support.Reset_Filter (Model);
      Return_Sort (Model);
      Set_Filter (Model, "");
      Invalidate_Visible (Model);
   end Clear_Filter;

   function Search_Scope_Of
     (Model : Window_Model)
      return Files.UI_Types.Search_Scope is
     (Scope_Of (Model.Search_Choices));

   --  The choices made to search in Scope, where they do not already: a
   --  search below the folder goes into its subfolders.
   procedure Follow_Scope (Model : in out Window_Model; Scope : Files.UI_Types.Search_Scope) is
      Choice : Files.Filter_Terms.Choices renames Model.Search_Choices;
   begin
      if Scope_Of (Choice) = Scope then
         return;
      end if;
      Choice.In_Contents := Scope = Files.UI_Types.Search_Contents;
      if Scope = Files.UI_Types.Filter_Here then
         Choice.Place := Files.Filter_Terms.This_Folder;
      elsif Choice.Place = Files.Filter_Terms.This_Folder then
         Choice.Place := Files.Filter_Terms.Subfolders;
      end if;
   end Follow_Scope;

   function Search_Results_Are_Active
     (Model : Window_Model)
      return Boolean is
     (Model.Search_Results_Active);

   function Search_Query
     (Model : Window_Model)
      return String is
     (To_String (Model.Search_Query));

   procedure Note_Search_Results
     (Model : in out Window_Model;
      Scope : Files.UI_Types.Search_Scope;
      Query : String) is
   begin
      Touch (Model);
      Support.Touch_Listing (Model);
      Follow_Scope (Model, Scope);
      Model.Search_Results_Active := Scope /= Files.UI_Types.Filter_Here;
      Model.Results_Hide_Hidden := False;
      Model.Search_Query :=
        (if Model.Search_Results_Active then To_Unbounded_String (Query) else Null_Unbounded_String);
      Invalidate_Visible (Model);
   end Note_Search_Results;

   procedure Note_Search_Running (Model : in out Window_Model) is
   begin
      Touch (Model);
      Model.Search_Running := Model.Search_Results_Active;
      Model.Search_Batches := 0;
      Model.Search_Kept.Clear;
      Model.Search_Stopped := False;
      Model.Search_Looked_At := 0;
   end Note_Search_Running;

   procedure Note_Search_Stopped (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Search_Stopped := Model.Search_Results_Active;
   end Note_Search_Stopped;

   function Search_Is_Running (Model : Window_Model) return Boolean is (Model.Search_Running);

   function Search_Was_Stopped (Model : Window_Model) return Boolean is
     (Model.Search_Stopped and then Model.Search_Results_Active);

   procedure Note_Looked_At (Model : in out Window_Model; Count : Natural) is
   begin
      Model.Search_Looked_At := Count;
   end Note_Looked_At;

   function Search_Was_Wide (Model : Window_Model) return Boolean is
     (Model.Search_Results_Active and then Model.Search_Looked_At > Wide_Search);

   function Batches_Added (Model : Window_Model) return Natural is (Model.Search_Batches);

   procedure Add_Found
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector) is
   begin
      Model.Search_Batches := Model.Search_Batches + 1;
      if Items.Is_Empty or else not Model.Search_Results_Active then
         return;
      end if;
      Touch (Model);
      Model.Items.Append (Items);
      Invalidate_Visible (Model);
      --  Sorted in; what is selected or renamed stays the same file.
      Resort_Items (Model);
   end Add_Found;

   function Results (Model : Window_Model) return Files.Items.Item_Vectors.Vector is (Model.Items);

   procedure Keep_Results
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector) is
   begin
      Model.Search_Kept := Items;
   end Keep_Results;

   function Kept_Results (Model : Window_Model) return Files.Items.Item_Vectors.Vector is (Model.Search_Kept);

   procedure Keep_Found_Places
     (Model : Window_Model;
      Items : in out Files.Items.Item_Vectors.Vector)
   is
      package Index_Maps is new Ada.Containers.Hashed_Maps
        (Key_Type        => Unbounded_String,
         Element_Type    => Positive,
         Hash            => Ada.Strings.Unbounded.Hash,
         Equivalent_Keys => "=");
      Kept : Index_Maps.Map;
   begin
      for Index in 1 .. Model.Search_Kept.Last_Index loop
         Kept.Include (Model.Search_Kept (Index).Full_Path, Index);
      end loop;
      for Item of Items loop
         if Kept.Contains (Item.Full_Path) then
            declare
               Was : Files.Items.Directory_Item renames Model.Search_Kept (Kept.Element (Item.Full_Path));
            begin
               Item.Found := Was.Found;
               Item.Hidden := Item.Hidden or else Was.Hidden;
            end;
         end if;
      end loop;
   end Keep_Found_Places;

   procedure Clear_Search_Results
     (Model : in out Window_Model) is
   begin
      Touch (Model);
      Support.Touch_Listing (Model);
      Support.Reset_Search (Model);
      Invalidate_Visible (Model);
   end Clear_Search_Results;

end Files.Model.Filtering;
