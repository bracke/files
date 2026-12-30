with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Hostkit.Path_Text;
separate (Files.Refresh)
   function Start
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Force : Boolean := False;
      Select_Name : String := "";
      Select_Path : String := "";
      Search_Again : Boolean := False;
      Shown_Only : Boolean := False) return Files.Operation_Results.Operation_Result
   is
      use type Files.UI_Types.Search_Scope;
      Job : Files.Jobs.Process.Session;
      Searching : constant Boolean :=
        Search_Again and then Force and then Files.Model.Filtering.Search_Results_Are_Active (Model)
        and then Files.Model.Filtering.Search_Scope_Of (Model) /= Files.UI_Types.Filter_Here;
      --  A search's notice is about the results shown, not an operation's
      --  diagnostic: the read replaces it (with its own, when it searches).
      Previous_Error : constant String :=
        (if Files.File_System.Search.Is_Notice (Files.Model.Last_Error_Key (Model)) then ""
         else Files.Model.Last_Error_Key (Model));
      Work : Request :=
        (Root => To_Unbounded_String (Files.Model.Current_Path (Model)),
         Context_Revision => Files.Model.Listing_Revision (Model), Settings => Settings,
         Previous => Files.Model.Directory_Signature_Of (Model),
         --  A failed listing must be retried even when the directory signature
         --  is unchanged. Preserve operation errors, which a reload cannot fix.
         Recent => Files.Model.Recent.In_Recent_View (Model),
         Force => Force or else Previous_Error = Files.IO.Errors.Directory_Load_Key,
         --  An empty value means preserve the selection that is current when
         --  the read completes. A nonempty operation-requested name wins.
         Selection => To_Unbounded_String (Select_Name),
         Error_Key => (if Previous_Error = Files.IO.Errors.Directory_Load_Key then Null_Unbounded_String
                       else To_Unbounded_String (Previous_Error)),
         Select_Path => To_Unbounded_String (Select_Path),
         Searched =>
           (if Searching then Files.Model.Filtering.Search_Scope_Of (Model) else Files.UI_Types.Filter_Here),
         Query => (if Searching then To_Unbounded_String (Files.Model.Filtering.Search_Query (Model))
                   else Null_Unbounded_String),
         others => <>);

      --  The results shown are read again where they are now, with
      --  the item the operation made: a rename moved some, and the trash is
      --  no place results were found in.
      procedure Ask_For_Shown is
         package Path_Maps is new Ada.Containers.Indefinite_Hashed_Maps
           (Key_Type        => String,
            Element_Type    => String,
            Hash            => Ada.Strings.Hash,
            Equivalent_Keys => "=");
         --  Where each path moved from ended up, by all the moves after it.
         Ends : Path_Maps.Map;
         Seen : Files.Types.String_Sets.Set;

         procedure Ask (Path : String) is
         begin
            if Path /= "" and then not Seen.Contains (Path) then
               Seen.Insert (Path);
               Work.Shown.Append (To_Unbounded_String (Path));
            end if;
         end Ask;

         --  Where Path is now: moved itself, or in a folder that was.
         function Now (Path : String) return String is
            Folder : constant String :=
              (if Path = "" or else Ends.Is_Empty then "" else Files.IO.Fs_Primitives.Parent_Directory (Path));
         begin
            if Ends.Contains (Path) then
               return Ends.Element (Path);
            elsif Folder = "" or else Folder'Length >= Path'Length then
               return Path;
            end if;
            declare
               There : constant String := Now (Folder);
            begin
               return
                 (if There = Folder then Path
                  else Hostkit.Fs.Join (There, Hostkit.Path_Text.Leaf (Path)));
            end;
         end Now;

         --  The results shown, then those kept before and shown no longer.
         Before : Files.Items.Item_Vectors.Vector := Files.Model.Filtering.Results (Model);
         Shown  : constant Natural := Natural (Before.Length);
         Kept   : Files.Items.Item_Vectors.Vector;
         Known  : Files.Types.String_Sets.Set;
      begin
         for Move of reverse Files.Model.Recent.Queued_Path_Moves (Model) loop
            if Files.Types."=" (Move.Kind, Files.Types.Moved)
              and then not Files.File_System.Trash.Is_Trash_Files_Directory
                (Files.IO.Fs_Primitives.Parent_Directory (To_String (Move.To)))
            then
               Ends.Include (To_String (Move.From), Now (To_String (Move.To)));
            end if;
         end loop;
         Before.Append (Files.Model.Filtering.Kept_Results (Model));
         for Index in 1 .. Before.Last_Index loop
            declare
               Item : Files.Items.Directory_Item := Before (Index);
               Path : constant String := Now (To_String (Item.Full_Path));
            begin
               if Index <= Shown then
                  Ask (Path);
               end if;
               if not Known.Contains (Path) then
                  --  A name's own dot hides it no longer once it is another.
                  if To_String (Item.Full_Path) /= Path and then Ada.Strings.Unbounded.Index (Item.Name, ".") = 1 then
                     Item.Hidden := False;
                  end if;
                  Item.Full_Path := To_Unbounded_String (Path);
                  Known.Insert (Path);
                  Kept.Append (Item);
               end if;
            end;
         end loop;
         --  A result deleted and brought back out of the trash is one again.
         for Move of Files.Model.Recent.Queued_Path_Moves (Model) loop
            if Files.Types."=" (Move.Kind, Files.Types.Moved)
              and then Files.File_System.Trash.Is_Trash_Files_Directory
                (Files.IO.Fs_Primitives.Parent_Directory (To_String (Move.From)))
              and then Known.Contains (To_String (Move.To))
            then
               Ask (To_String (Move.To));
            end if;
         end loop;
         Files.Model.Filtering.Keep_Results (Model, Kept);
         Ask (Select_Path);
      end Ask_For_Shown;
   begin
      if not Force and then (Work.Recent or else Files.Model.Filtering.Search_Results_Are_Active (Model)) then
         return (Status => Files.Operation_Results.Operation_Success, others => <>);
      elsif Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         --  The modal job's own result may not cover this read (a show-hidden
         --  change shared from another window while it ran): the reload is
         --  owed, and Resume_Owed starts it once the job is done.
         Files.Model.Note_Owed_Refresh (Model, Force => Force, Select_Name => Select_Name, Select_Path => Select_Path);
         return (Status => Files.Operation_Results.Operation_Success, others => <>);
      elsif not Force
        and then (Files.Model.Rename.Is_Active (Model) or else Files.Model.Creation.Temporary_Item_Is_Active (Model)
                  or else Files.Model.Command_Palette.Is_Open (Model))
      then
         --  Replacing the items now would drop the edit or close the palette:
         --  the reload is owed, and Resume_Owed starts it once they are done.
         Files.Model.Note_Owed_Refresh
           (Model, Force => False, Select_Name => Select_Name, Select_Path => Select_Path);
         return (Status => Files.Operation_Results.Operation_Success, others => <>);
      end if;
      if not Force and then Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)) then
         return (Status => Files.Operation_Results.Operation_Success, others => <>);
      end if;
      if Search_Again then
         --  Its results stay, no longer searched for.
         Stop_Search (Model);
      end if;
      if Searching
        and then (Files.Model.Filtering.Search_Was_Stopped (Model)
                  or else (Shown_Only
                           and then (Work.Searched = Files.UI_Types.Search_Contents
                                     or else Files.Model.Filtering.Search_Was_Wide (Model))))
      then
         Work.Shown_Only := True;
         if Files.Model.Filtering.Search_Was_Stopped (Model) then
            Work.Kept_Notice := To_Unbounded_String ("search.stopped");
         elsif Files.File_System.Search.Is_Notice (Files.Model.Last_Error_Key (Model)) then
            Work.Kept_Notice := To_Unbounded_String (Files.Model.Last_Error_Key (Model));
         end if;
         Ask_For_Shown;
      end if;
      --  A commit or an add changes no file of the folder, but its marks.
      if not Work.Force then
         Note_Repository_Moved (Model, Moved => Work.Force);
      end if;
      Cancel (Model);
      Files.Jobs.Process.Reserve (Job);
      declare
         procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
         begin
            Write_Request (Stream, Work);
         end Write;
      begin
         Files.Jobs.Process.Launch_With_Request (Job, Files.Jobs.Helper_Modes.Refresh, Write'Access);
      end;
      Files.Model.Jobs.Set_Background_Refresh (Model, Job);
      Started_Count := (if Started_Count = Natural'Last then 0 else Started_Count + 1);
      --  This read covers the current view, so any reload owed to it is paid
      --  -- a forced one (thumbnails to make, a filter to apply) only by a
      --  forced read: else Resume_Owed still starts it once this one ends.
      if Force or else not Files.Model.Owed_Refresh_Force (Model) then
         Files.Model.Clear_Owed_Refresh (Model);
      end if;
      return (Status => Files.Operation_Results.Operation_Success, Path => Work.Root, others => <>);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Refresh");
         if Length (Work.Error_Key) = 0 then
            Files.Model.Set_Error (Model, Files.IO.Errors.Directory_Load_Key);
         end if;
         return (Status => Files.Operation_Results.Operation_Failed,
                 Error_Key => To_Unbounded_String (Files.Model.Last_Error_Key (Model)), others => <>);
   end Start;
