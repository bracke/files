separate (Files.Job_Drivers.Operation.Advance)
procedure Apply_Snapshot is
   use type Files.UI_Types.Search_Scope;
begin
   --  The view the operation ran in, read again by the helper. It
   --  selects the item the helper's model selected, by full path (search
   --  results may list two of one name), else by name; with neither,
   --  search results, and items only changed where they are, keep the
   --  window's selection where it still is. A
   --  folder listing deferred its thumbnails, which are owed. Read in
   --  the window's context as it stands (Choose made sure), the snapshot
   --  is the view now: a read owed to it -- the one stopped when this job
   --  began, say -- is settled, not run (and, over results, not searched
   --  for a second time); thumbnails still missing are owed again below.
   Files.Model.Clear_Owed_Refresh (Model);
   Files.Refresh.Reinstall_Listing
     (Model, Done.Items, Done.Signature,
      Recent         => Done.Recent,
      Searched       => Done.Searched,
      Query          => To_String (Work.Query),
      Select_Path    => To_String (Done.Selection_Path),
      Select_Name    => To_String (Done.Selection),
      Keep_Selection =>
        Work.Kind in Changes_In_Place or else Done.Searched /= Files.UI_Types.Filter_Here,
      Owe_Thumbnails => Done.Searched = Files.UI_Types.Filter_Here and then not Done.Recent,
      Show_Hidden    => Settings.Show_Hidden_Files,
      Error_Line     => To_String (Done.Visible_Error));
   --  The install sets the key alone: the {path} its message names and the
   --  notice beside it come with the helper's outcome.
   if Files.Model.Last_Error_Key (Model) = To_String (Done.Visible_Error)
     and then (Length (Done.Visible_Error_Path) > 0 or else Length (Done.Visible_Notice) > 0)
   then
      Say_Error (To_String (Done.Visible_Error));
   end if;
end Apply_Snapshot;
