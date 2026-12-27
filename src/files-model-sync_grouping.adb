with Files.Preference_Types;
with Ada.Calendar;
with Files.Grouping;
with Files.Calendar_Days;
with Files.Settings.Path_References;
with Files.Text_Case;
with Ada.Strings.Unbounded;
separate (Files.Model)
procedure Sync_Grouping
  (Model    : in out Window_Model;
   Settings : Files.Settings.Settings_Model)
is
   use type Files.Preference_Types.Group_Mode;
   use type Files.Preference_Types.View_Mode;
   use type Files.Text_Case.Path_Folding;
   Mode : constant Files.Preference_Types.Group_Mode :=
     (if Model.View_Value = Files.Preference_Types.Details then Settings.Group_By
      else Files.Preference_Types.No_Grouping);

   --  The day the modified bands count from. Within the day already banded
   --  by, one clock reading says so; only a new day (or a first banding)
   --  works the calendar out.
   function Current_Day return Ada.Calendar.Time is
      Now : Ada.Calendar.Time;
   begin
      if Mode /= Files.Preference_Types.Group_By_Modified then
         return Model.Grouping.Day;
      end if;
      Now := Ada.Calendar.Clock;
      if Model.Grouping.Day /= Files.Types.Unknown_Time
        and then Now >= Model.Grouping.Day
        and then Now < Model.Grouping.Next_Day
      then
         return Model.Grouping.Day;
      end if;
      return Files.Calendar_Days.Day_Start (Now);
   end Current_Day;

   Today : constant Ada.Calendar.Time := Current_Day;
   --  How the folder's paths match, as the window sampled it for this folder
   --  (Status_Samples.Name_Folding): the snapshot matches the rows' labels by
   --  it, so the bands must too.
   Folding : constant Files.Text_Case.Path_Folding :=
     (if Ada.Strings.Unbounded.Length (Model.Name_Folding.Path) > 0
        and then Ada.Strings.Unbounded.To_String (Model.Name_Folding.Path) = Current_Path (Model)
      then Model.Name_Folding.Folding
      else Files.Text_Case.Ask_Each_Path);
   Was_Grouped : constant Boolean := Model.Grouping.Mode /= Files.Preference_Types.No_Grouping;
   Inputs_Changed : constant Boolean :=
     Mode /= Model.Grouping.Mode
     or else (Mode = Files.Preference_Types.Group_By_Label
              and then (not Files.Settings.Path_References.Same_Labels (Settings, Model.Grouping.Labels)
                        or else Folding /= Model.Grouping.Folding))
     or else Today /= Model.Grouping.Day;
begin
   --  Folders open in place only in a list that is not grouped.
   if Mode /= Files.Preference_Types.No_Grouping and then not Model.Expanded.Is_Empty then
      Model.Expanded.Clear;
      Rebuild_Tree (Model);
   end if;
   if not Inputs_Changed and then Model.Grouping.Banded then
      return;
   end if;
   if Inputs_Changed then
      Model.Grouping.Mode := Mode;
      Model.Grouping.Day := Today;
      Model.Grouping.Next_Day :=
        (if Today = Files.Types.Unknown_Time then Files.Types.Unknown_Time
         else Files.Calendar_Days.Next_Day_Start (Today));
      if Mode = Files.Preference_Types.Group_By_Label then
         Model.Grouping.Labels := Files.Settings.Path_References.Path_Labels (Settings);
         Model.Grouping.Index := Files.Settings.Path_References.Index_Paths (Settings, Folding);
         Model.Grouping.Folding := Folding;
      else
         Model.Grouping.Labels.Clear;
         Model.Grouping.Index := (others => <>);
         Model.Grouping.Folding := Files.Text_Case.Ask_Each_Path;
      end if;
   end if;
   --  A changed grouping re-sorts, so each band holds the plain sort order
   --  and leaving a grouping restores it; the Recent view keeps its recency
   --  order and is only partitioned. Otherwise only replaced items (a new
   --  listing, a navigation) need regrouping, and a reload already sorted.
   if Inputs_Changed
     and then (Was_Grouped or else Mode /= Files.Preference_Types.No_Grouping)
     and then not Model.Recent_View_Active
   then
      Resort_Items (Model);
   elsif Inputs_Changed and then Was_Grouped and then Model.Recent_View_Active then
      --  The old grouping partitioned the recency order: restore it from the
      --  recent list before the new grouping (or none) partitions it again.
      Resort_Items
        (Model, Field_Sort => False, Recency => Files.Settings.Path_References.Recent_Paths (Settings));
   else
      --  Returns at once when the items are already in band order.
      Resort_Items (Model, Field_Sort => False);
   end if;
   Model.Grouping.Banded := True;
end Sync_Grouping;
