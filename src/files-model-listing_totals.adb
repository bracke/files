with Files.Model.Support;

package body Files.Model.Listing_Totals is

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;

   procedure Update_Scan
     (Model  : in out Window_Model;
      Change : not null access procedure (Scan : in out Files.Folder_Size.Session)) is
   begin
      Change (Model.Listing_Scan);
   end Update_Scan;

   function Is_Current (Model : Window_Model; Wanted : Boolean) return Boolean is
     (Model.Listing_Targeted
      and then Model.Listing_Wanted = Wanted
      and then (not Wanted or else Model.Listing_Rows_Revision = Model.Rows_Revision_Value));

   procedure Retarget
     (Model  : in out Window_Model;
      Wanted : Boolean)
   is
      use type Files.Types.Item_Kind;
      Dropped : Files.Types.String_Vectors.Vector;
   begin
      if not Wanted then
         declare
            Had : constant Boolean := not Model.Listing_Totals.Is_Empty;
         begin
            Support.Clear_Listing_Totals (Model);
            if Had then
               Resort_For_Totals (Model);
            end if;
         end;
      else
         Model.Listing_Folders.Clear;
         for Item of Model.Items loop
            if Item.Kind = Files.Types.Directory_Item then
               Model.Listing_Folders.Include (Item.Full_Path, Item.Modified_Time);
            end if;
         end loop;
         --  A size of a folder gone from the listing is of no row.
         for Position in Model.Listing_Totals.Iterate loop
            if not Model.Listing_Folders.Contains (Folder_Size_Maps.Key (Position)) then
               Dropped.Append (Folder_Size_Maps.Key (Position));
            end if;
         end loop;
         for Path of Dropped loop
            Model.Listing_Totals.Delete (Path);
         end loop;
         if not Dropped.Is_Empty then
            Support.Note_Listing_Totals (Model);
         end if;
      end if;
      Model.Listing_Targeted := True;
      Model.Listing_Wanted := Wanted;
      Model.Listing_Rows_Revision := Model.Rows_Revision_Value;
   end Retarget;

   procedure For_Each_Unmeasured
     (Model : Window_Model;
      Visit : not null access procedure
        (Path : Ada.Strings.Unbounded.Unbounded_String; Listed : Ada.Calendar.Time)) is
   begin
      for Position in Model.Listing_Folders.Iterate loop
         if not Model.Listing_Totals.Contains (Folder_Time_Maps.Key (Position)) then
            Visit (Folder_Time_Maps.Key (Position), Folder_Time_Maps.Element (Position));
         end if;
      end loop;
   end For_Each_Unmeasured;

   procedure Note
     (Model    : in out Window_Model;
      Measured : Files.Folder_Size.Measurement_Vectors.Vector)
   is
      Changed : Boolean := False;
   begin
      for Folder of Measured loop
         declare
            Listed : constant Folder_Time_Maps.Cursor := Model.Listing_Folders.Find (Folder.Path);
         begin
            if Folder_Time_Maps.Has_Element (Listed) then
               if Folder.Listed = Files.Types.Unknown_Time or else Folder.Listed = Folder_Time_Maps.Element (Listed)
               then
                  Model.Listing_Totals.Include (Folder.Path, Folder.Result);
                  Changed := True;
               else
                  --  Measured as it was before it changed: asked for again.
                  Model.Listing_Targeted := False;
               end if;
               if Model.Listing_Progress_Path = Folder.Path and then Model.Listing_Progress_Bytes /= 0 then
                  Model.Listing_Progress_Bytes := 0;
                  Changed := True;
               end if;
            end if;
         end;
      end loop;
      if Changed then
         Support.Note_Listing_Totals (Model);
         --  A sort by size reads the full sizes: the folder takes its place.
         Resort_For_Totals (Model);
      end if;
   end Note;

   procedure Note_Progress
     (Model : in out Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String;
      Bytes : Long_Long_Integer) is
   begin
      if Bytes <= 0
        or else not Model.Listing_Folders.Contains (Path)
        or else Model.Listing_Totals.Contains (Path)
        or else (Model.Listing_Progress_Path = Path and then Model.Listing_Progress_Bytes = Bytes)
      then
         return;
      end if;
      Model.Listing_Progress_Path := Path;
      Model.Listing_Progress_Bytes := Bytes;
      Support.Note_Listing_Totals (Model);
   end Note_Progress;

   function Total_Of
     (Model : Window_Model;
      Path  : Ada.Strings.Unbounded.Unbounded_String)
      return Total
   is
      Found : constant Folder_Size_Maps.Cursor := Model.Listing_Totals.Find (Path);
   begin
      if Folder_Size_Maps.Has_Element (Found) then
         return
           (if Folder_Size_Maps.Element (Found).Available
            then (State => Files.Types.Total_Known, Bytes => Folder_Size_Maps.Element (Found).Total_Bytes)
            else (State => Files.Types.Total_Unmeasured, Bytes => 0));
      elsif Model.Listing_Progress_Bytes /= 0 and then Model.Listing_Progress_Path = Path then
         return (State => Files.Types.Total_Counting, Bytes => Model.Listing_Progress_Bytes);
      else
         return (State => Files.Types.Total_Waiting, Bytes => 0);
      end if;
   end Total_Of;

   procedure Show_Space (Model : in out Window_Model; Shown : Boolean) is
   begin
      if Model.Space_Shown = Shown then
         return;
      end if;
      Support.Touch (Model);
      Model.Space_Shown := Shown;
      if Shown then
         Borrow_Sort (Model, Files.Types.Sort_Size, Ascending => False);
         Model.Main_View_Scroll := 0;
      else
         Return_Sort (Model);
      end if;
   end Show_Space;

   function Space_Is_Shown (Model : Window_Model) return Boolean is (Model.Space_Shown);

   function Revision (Model : Window_Model) return Natural is (Model.Listing_Totals_Revision);

end Files.Model.Listing_Totals;
