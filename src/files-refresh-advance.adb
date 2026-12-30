separate (Files.Refresh)
   function Advance
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Boolean
   is
      use type Files.UI_Types.Search_Scope;
      Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Refresh (Model);
      Work : Request;
      Done : Outcome;
      Finished, Cancelled : Boolean;
      Matching : Boolean := False;
      Requested : Request_Identity;
      Unreadable : Boolean := False;

      --  A request that cannot be read (cut short, or cut to nothing) says
      --  neither which folder the read was of nor what it was to select: the
      --  read is let go and owed as Owe_Reload owes one -- forced, selecting
      --  nothing -- so no read it stood for is lost.
      procedure Owe_Unreadable is
      begin
         Cancel (Model);
         Files.Model.Note_Owed_Refresh (Model, True, Select_Name => "");
         Note_Dropped;
         Unreadable := True;
      end Owe_Unreadable;

      --  Read what Read reads from Job's request into Into, or owe the read
      --  as Owe_Unreadable does when it cannot be read.
      generic
         type Record_Read is private;
         with function Read (Path : String) return Record_Read;
      procedure Read_Or_Owe (Into : in out Record_Read);

      procedure Read_Or_Owe (Into : in out Record_Read) is
      begin
         Into := Read (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Request_File));
      exception
         when Failure : others =>
            Files.Diagnostics.Note (Failure, "Files.Refresh");
            Owe_Unreadable;
      end Read_Or_Owe;

      procedure Read_Identity is new Read_Or_Owe (Request_Identity, Read_Request_Identity);
      procedure Read_Work is new Read_Or_Owe (Request, Read_Request);

      function Advance_Search return Boolean is separate;
   begin
      if not Files.Jobs.Process.Active (Job) then
         return False;
      end if;
      --  Read only the request header from local transport. A navigation or edit
      --  must discard even a helper still blocked on the previous directory.
      Read_Identity (Requested);
      if Unreadable then
         return False;
      elsif Requested.Root /= Files.Model.Current_Path (Model) then
         Cancel (Model);
         Note_Dropped;
         return False;
      elsif Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         --  A modal job stops the read under the one rule (Owe_In_Flight,
         --  which every job's start runs first, so this is only a guard).
         Owe_In_Flight (Model);
         Note_Dropped;
         return False;
      elsif Files.Model.Filtering.Search_Is_Running (Model) then
         --  Nothing done to the results meanwhile makes it stale: what does
         --  ends it.
         return Advance_Search;
      elsif Requested.Context_Revision /= Files.Model.Listing_Revision (Model) then
         Owe_Reload (Model, Job, Keep_Selection => True);
         Cancel (Model);
         Note_Dropped;
         return False;
      elsif Files.Model.Command_Palette.Is_Open (Model)
        or else Files.Model.Rename.Is_Active (Model)
        or else Files.Model.Creation.Temporary_Item_Is_Active (Model)
      then
         --  Replacing the items would close the palette or drop the edit the
         --  user opened while this read ran: keep the result until they finish.
         return False;
      end if;
      Files.Jobs.Process.Poll (Job, Finished, Cancelled);
      if not Finished then
         return False;
      end if;
      Cancel (Model); --  Job keeps the finished transport alive through result collection.
      Read_Work (Work);
      if Unreadable then
         return False;
      end if;
      Matching :=
        Answers_View
          (Model, Settings, To_String (Work.Root), Work.Recent, Work.Context_Revision, Work.Settings, Work.Searched,
           To_String (Work.Query));
      if not Matching and then not Cancelled
        and then Work.Root = Files.Model.Current_Path (Model)
      then
         Owe_Reload (Model, Job, Keep_Selection => True);
      end if;
      if not Matching or else Cancelled then
         Note_Dropped;
         return False;
      end if;
      Done := Read_Outcome (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Result_File));
      if not Done.Success then
         Note_Failed;
         if Length (Work.Error_Key) = 0 then
            Files.Model.Set_Error (Model, To_String (Done.Error_Key));
         end if;
         return False;
      end if;
      declare
         --  The error kept from before the read, else a search's notice.
         Wanted : constant String :=
           (if Length (Work.Error_Key) = 0 and then Work.Searched /= Files.UI_Types.Filter_Here
            then To_String (Done.Notice)
            else To_String (Work.Error_Key));
      begin
         if Done.Reloaded then
            if Work.Shown_Only then
               Files.Model.Filtering.Keep_Found_Places (Model, Done.Items);
            elsif Work.Searched /= Files.UI_Types.Filter_Here then
               Files.Model.Filtering.Note_Looked_At (Model, Done.Looked_At);
            end if;
            Reinstall_Listing
              (Model, Done.Items, Done.Signature,
               Recent        => Work.Recent,
               Searched      => Work.Searched,
               Query         => To_String (Work.Query),
               Select_Path   => To_String (Work.Select_Path),
               Select_Name   => To_String (Work.Selection),
               Fresh_Details => Work.Force,
               Show_Hidden   => Settings.Show_Hidden_Files,
               Error_Line    => Wanted);
         else
            Settle_Unchanged (Model, Done.Signature, Wanted, Settings.Show_Hidden_Files);
         end if;
      end;
      return Done.Reloaded;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Refresh");
         Note_Failed;
         Cancel (Model);
         if Matching and then Length (Work.Error_Key) = 0 then
            Files.Model.Set_Error (Model, Files.IO.Errors.Directory_Load_Key);
         end if;
         return False;
   end Advance;
