with Files.Text_Case;
with Ada.Strings.Fixed;
with Files.Model.Tree_Panel;
with Files.Folder_Tree;
with Files.Jobs.Process;
with Files.Model.Recent;
with Files.Model.Info_Pane;
with Files.Model.Filtering;
with Files.Model.Creation;
with Files.Model.Jobs;
with Files.Quick_Look.Preparation;
with Files.Jobs.Helper_Modes;
with Files.Diagnostics;
with Ada.Directories;
with Ada.IO_Exceptions;
with Ada.Streams;
with Ada.Strings.Unbounded;
with Files.IO.Record_Fields;
with Files.Text_Basics;
with Files.File_System.Git_Marks;
with Files.File_System.Trash;
with Files.File_Types;
with Files.Filter_Terms;
with Files.Label_Names;
with Files.Preference_Types;
with Files.Settings.Path_References;
with Files.Job_Payloads;
with Files.Jobs.Records;
with Files.IO.Lease_Streams;
with Files.IO.Errors;
with Files.IO.Fs_Primitives;
with Hostkit.Fs;
with Hostkit.Mounts;
with Files.Path_Checks;
with Files.Model.Command_Palette;
with Files.Model.Quick_Look;
with Files.Model.Rename;
with Files.Model.Selection;

package body Files.Refresh is
   use Ada.Strings.Unbounded;
   use type Files.Operation_Results.Operation_Status;

   Request_Header : constant String := "files-refresh-request-3";
   Result_Header : constant String := "files-refresh-result-3";

   --  More items than any search shows, with one added (Request.Shown).
   Max_Shown : constant := 100_000;

   type Request is record
      Root : Files.Types.UString;
      Context_Revision : Natural;
      Settings : Files.Settings.Settings_Model;
      Previous : Files.File_System_Types.Directory_Signature;
      Recent : Boolean;
      Force : Boolean;
      Selection : Files.Types.UString;
      Error_Key : Files.Types.UString;
      --  The full path to select, winning over Selection.
      Select_Path : Files.Types.UString;
      --  The scope whose results the window shows, to search again for
      --  Query rather than list the folder; Filter_Here lists it.
      Searched : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Query : Files.Types.UString;
      --  A new search (Start_Search): what is found is published in batches
      --  as it is found, and only the rest with the result.
      New_Search : Boolean := False;
      --  The results shown are not searched for again: only the items at
      --  Shown are read.
      Shown_Only : Boolean := False;
      --  The notice those results have.
      Kept_Notice : Files.Types.UString;
      Shown : Files.Types.String_Vectors.Vector;
   end record;

   --  The helper publishes the Index-th batch of a new search's finds under
   --  this name.
   function Batch_Name (Index : Positive) return String is
     ("found-" & Files.Text_Basics.Natural_Text (Index));

   type Outcome is record
      Success : Boolean := False;
      Reloaded : Boolean := False;
      Items : Files.Items.Item_Vectors.Vector;
      Signature : Files.File_System_Types.Directory_Signature;
      Error_Key : Files.Types.UString;
      --  A search's notice (as Files.File_System.Search.Search_Folder gives it), or "".
      Notice : Files.Types.UString;
      --  How many files and folders a search looked at.
      Looked_At : Natural := 0;
   end record;

   function Request_Paths_Are_Consistent
     (Root, Previous_Path : String;
      Recent              : Boolean) return Boolean is
   begin
      if Recent then
         return Root = "" and then Previous_Path = "";
      end if;
      return Files.Path_Checks.Valid_Absolute_Path (Root)
        and then Files.Path_Checks.Valid_Absolute_Path (Previous_Path);
   end Request_Paths_Are_Consistent;

   function Is_Consistent (Done : Outcome) return Boolean is
     (Done.Success = (Length (Done.Error_Key) = 0)
      and then (not Done.Reloaded or else Done.Success));

   procedure Write_Request
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Work : Request)
   is
   begin
      if not Request_Paths_Are_Consistent
        (To_String (Work.Root), To_String (Work.Previous.Path), Work.Recent)
      then
         raise Ada.Directories.Use_Error;
      end if;
      String'Output (Stream, Request_Header);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Root), Files.Jobs.Records.Max_Path_Length);
      Natural'Output (Stream, Work.Context_Revision);
      Files.Job_Payloads.Write_Settings (Stream, Work.Settings);
      Files.Jobs.Records.Write_Signature (Stream, Work.Previous);
      Boolean'Output (Stream, Work.Recent);
      Boolean'Output (Stream, Work.Force);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Selection), Files.Jobs.Records.Max_Path_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Error_Key), Files.Jobs.Records.Max_Error_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Select_Path), Files.Jobs.Records.Max_Path_Length);
      Files.UI_Types.Search_Scope'Output (Stream, Work.Searched);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Query), Files.Jobs.Records.Max_Text_Length);
      Boolean'Output (Stream, Work.New_Search);
      Boolean'Output (Stream, Work.Shown_Only);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Kept_Notice), Files.Jobs.Records.Max_Error_Length);
      Files.IO.Record_Fields.Output_Strings (Stream, Work.Shown, Max_Shown, Files.Jobs.Records.Max_Path_Length);
   end Write_Request;

   procedure Read_Request_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Work   : out Request) is
   begin
      Work.Root :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Work.Context_Revision := Natural'Input (Stream);
      Work.Settings := Files.Job_Payloads.Read_Settings (Stream);
      Work.Previous := Files.Jobs.Records.Read_Signature (Stream);
      Work.Recent := Boolean'Input (Stream);
      Work.Force := Boolean'Input (Stream);
      Work.Selection :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Work.Error_Key :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Work.Select_Path :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Work.Searched := Files.UI_Types.Search_Scope'Input (Stream);
      Work.Query :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Text_Length));
      Work.New_Search := Boolean'Input (Stream);
      Work.Shown_Only := Boolean'Input (Stream);
      Work.Kept_Notice :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Work.Shown := Files.IO.Record_Fields.Input_Strings
        (Stream, Max_Count => Max_Shown, Max_Length => Files.Jobs.Records.Max_Path_Length);
   end Read_Request_Body;

   function Request_Is_Consistent (Work : Request) return Boolean is
     (Request_Paths_Are_Consistent (To_String (Work.Root), To_String (Work.Previous.Path), Work.Recent));

   function Read_Request_Record is new Files.IO.Lease_Streams.Read_Record
     (Request, Read_Request_Body, Request_Is_Consistent);

   function Read_Request (Path : String) return Request is
     (Read_Request_Record (Path, Request_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   --  A request's leading fields: what a poll compares with the window.
   type Request_Identity is record
      Root             : Files.Types.UString;
      Context_Revision : Natural := 0;
   end record;

   procedure Read_Identity_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Ident  : out Request_Identity) is
   begin
      Ident.Root :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Ident.Context_Revision := Natural'Input (Stream);
   end Read_Identity_Body;

   function Identity_Is_Consistent (Ident : Request_Identity) return Boolean is
     (Length (Ident.Root) = 0 or else Files.Path_Checks.Valid_Absolute_Path (To_String (Ident.Root)));

   function Read_Identity_Record is new Files.IO.Lease_Streams.Read_Record
     (Request_Identity, Read_Identity_Body, Identity_Is_Consistent, Whole => False);

   function Read_Request_Identity (Path : String) return Request_Identity is
     (Read_Identity_Record (Path, Request_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   procedure Write_Outcome
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Done : Outcome)
   is
   begin
      if not Is_Consistent (Done) then
         raise Ada.IO_Exceptions.Use_Error;
      end if;
      String'Output (Stream, Result_Header);
      Boolean'Output (Stream, Done.Success);
      Boolean'Output (Stream, Done.Reloaded);
      Files.Job_Payloads.Write_Items (Stream, Done.Items);
      Files.Jobs.Records.Write_Signature (Stream, Done.Signature);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Error_Key), Files.Jobs.Records.Max_Error_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Notice), Files.Jobs.Records.Max_Error_Length);
      Natural'Output (Stream, Done.Looked_At);
   end Write_Outcome;

   procedure Read_Outcome_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Done   : out Outcome) is
   begin
      Done.Success := Boolean'Input (Stream);
      Done.Reloaded := Boolean'Input (Stream);
      Done.Items := Files.Job_Payloads.Read_Items (Stream);
      Done.Signature := Files.Jobs.Records.Read_Signature (Stream);
      Done.Error_Key :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Done.Notice :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Done.Looked_At := Natural'Input (Stream);
   end Read_Outcome_Body;

   function Read_Outcome_Record is new Files.IO.Lease_Streams.Read_Record
     (Outcome, Read_Outcome_Body, Is_Consistent);

   function Read_Outcome (Path : String) return Outcome is
     (Read_Outcome_Record (Path, Result_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   --  Advance's count of reads dropped unshown (Dropped_Reads); the
   --  window's thread alone moves it.
   Dropped_Count : Natural := 0;

   function Dropped_Reads return Natural is (Dropped_Count);

   procedure Note_Dropped is
   begin
      Dropped_Count := (if Dropped_Count = Natural'Last then 0 else Dropped_Count + 1);
   end Note_Dropped;

   --  Advance's count of reads that failed (Failed_Reads); the window's
   --  thread alone moves it.
   Failed_Count : Natural := 0;

   function Failed_Reads return Natural is (Failed_Count);

   procedure Note_Failed is
   begin
      Failed_Count := (if Failed_Count = Natural'Last then 0 else Failed_Count + 1);
   end Note_Failed;

   --  Start's count of reads launched (Reads_Started); the window's thread
   --  alone moves it.
   Started_Count : Natural := 0;

   function Reads_Started return Natural is (Started_Count);

   --  Reinstall_Listing's count of listings installed (Listings_Installed);
   --  the window's thread alone moves it.
   Installed_Count : Natural := 0;

   function Listings_Installed return Natural is (Installed_Count);

   procedure Cancel (Model : in out Files.Model.Window_Model) is
      Empty : Files.Jobs.Process.Session;
   begin
      Files.Model.Jobs.Set_Background_Refresh (Model, Empty);
   end Cancel;

   --  Note the repository's state now as the one the marks are read at.
   --
   --  @param Model Window whose folder to look at.
   --  @param Moved Whether it differs from the one noted before.
   procedure Note_Repository_Moved (Model : in out Files.Model.Window_Model; Moved : out Boolean);

   function Start
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Force : Boolean := False;
      Select_Name : String := "";
      Select_Path : String := "";
      Search_Again : Boolean := False;
      Shown_Only : Boolean := False) return Files.Operation_Results.Operation_Result is separate;

   procedure Resume_Owed
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      if not Files.Model.Refresh_Is_Owed (Model)
        or else Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
        or else Files.Model.Jobs.Foreground_Job_Is_Active (Model)
      then
         return;
      end if;

      declare
         Retry : constant Files.Operation_Results.Operation_Result :=
           Start (Model, Settings,
                  Force       => Files.Model.Owed_Refresh_Force (Model),
                  Select_Name => Files.Model.Owed_Refresh_Selection (Model),
                  Select_Path => Files.Model.Owed_Refresh_Path (Model),
                  --  Search results shown now are searched again: a
                  --  listing put in their place would pass for them.
                  Search_Again => True);
      begin
         --  A launch settles the debt inside Start. A launch failure has
         --  already reported its error; retrying it every poll would not help.
         if Retry.Status = Files.Operation_Results.Operation_Failed then
            Files.Model.Clear_Owed_Refresh (Model);
         end if;
      end;
   end Resume_Owed;

   --  The one rule for a read stopped before its answer is shown: a read
   --  of a folder the window has left is owed to nothing (and counted as
   --  dropped); one of the folder still on screen is owed as forced as it
   --  was, with the item it was to select only when Keep_Selection (a read
   --  gone stale because something listing-visible changed keeps it; a read
   --  a job stops does not: the job selects its own, which a later read
   --  must not take back). A request that cannot be read is owed forced
   --  and selects nothing, so no read it stood for is lost.
   procedure Owe_Reload
     (Model          : in out Files.Model.Window_Model;
      Job            : Files.Jobs.Process.Session;
      Keep_Selection : Boolean) is
   begin
      declare
         Stale : constant Request := Read_Request (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Request_File));
      begin
         if Stale.Root /= Files.Model.Current_Path (Model) then
            Note_Dropped;
         elsif Keep_Selection then
            Files.Model.Note_Owed_Refresh
              (Model, Stale.Force, To_String (Stale.Selection), Select_Path => To_String (Stale.Select_Path));
         else
            Files.Model.Note_Owed_Refresh (Model, Stale.Force, Select_Name => "");
         end if;
      end;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Refresh");
         Files.Model.Note_Owed_Refresh (Model, True, "");
   end Owe_Reload;

   procedure Owe_In_Flight (Model : in out Files.Model.Window_Model) is
      Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Refresh (Model);
   begin
      if Files.Model.Filtering.Search_Is_Running (Model) then
         Stop_Search (Model);
      elsif Files.Jobs.Process.Active (Job) then
         Owe_Reload (Model, Job, Keep_Selection => False);
         Cancel (Model);
      end if;
   end Owe_In_Flight;

   --  How every view shown anew ends: Error_Line on the error line (set
   --  only when it differs) and the selected item's details read.
   procedure Settle_Shown
     (Model       : in out Files.Model.Window_Model;
      Error_Line  : String;
      Show_Hidden : Boolean) is
   begin
      if Files.Model.Last_Error_Key (Model) /= Error_Line then
         Files.Model.Set_Error (Model, Error_Line);
      end if;
      Ensure_Selected_Item_Extra (Model, Show_Hidden);
   end Settle_Shown;

   --  The state of the repository the folder shown lies in, or "": none for
   --  a list of items from many folders, nor on a network drive, where the
   --  background listing marks nothing either.
   function Repository_State_Now (Model : Files.Model.Window_Model) return String is
     (if Files.Model.Recent.In_Recent_View (Model)
        or else Files.Model.Filtering.Search_Results_Are_Active (Model)
        or else Hostkit.Mounts.Is_Network_Path (Files.Model.Current_Path (Model))
      then ""
      else Files.File_System.Git_Marks.State_Of (Files.Model.Current_Path (Model)));

   procedure Note_Repository_Moved (Model : in out Files.Model.Window_Model; Moved : out Boolean) is
      Now : constant String := Repository_State_Now (Model);
   begin
      Moved := Now /= Files.Model.Repository_State (Model);
      Files.Model.Set_Repository_State (Model, Now);
   end Note_Repository_Moved;

   procedure Settle_Listed
     (Model          : in out Files.Model.Window_Model;
      Items          : Files.Items.Item_Vectors.Vector;
      Signature      : Files.File_System_Types.Directory_Signature;
      Owe_Thumbnails : Boolean;
      Error_Line     : String;
      Show_Hidden    : Boolean) is
   begin
      Files.Model.Set_Directory_Signature (Model, Signature);
      --  Once the listing it refreshes is the current one: a debt noted
      --  before the view moved would be moot.
      --  A background listing is owed for what this one left out: the
      --  thumbnails of new images, and the look inside each folder that
      --  shows an empty one as empty (not on a network drive, where the
      --  background listing does not look either), and the items' git marks.
      if Owe_Thumbnails then
         Files.Model.Set_Repository_State (Model, Repository_State_Now (Model));
      end if;
      if Owe_Thumbnails
        and then (Files.File_System.Thumbnails_Missing (Items)
                  or else (Files.Model.Repository_State (Model) /= "" and then not Items.Is_Empty)
                  or else (Files.File_System.Folders_Unprobed (Items)
                           and then not Files.Model.Recent.In_Recent_View (Model)
                           and then not Files.Model.Filtering.Search_Results_Are_Active (Model)
                           and then not Hostkit.Mounts.Is_Network_Path (Files.Model.Current_Path (Model))))
      then
         Files.Model.Note_Owed_Refresh (Model, Force => True, Select_Name => "");
      end if;
      Settle_Shown (Model, Error_Line, Show_Hidden);
   end Settle_Listed;

   procedure Settle_Unchanged
     (Model       : in out Files.Model.Window_Model;
      Signature   : Files.File_System_Types.Directory_Signature;
      Error_Line  : String;
      Show_Hidden : Boolean) is
   begin
      Files.Model.Set_Directory_Signature (Model, Signature);
      Settle_Shown (Model, Error_Line, Show_Hidden);
   end Settle_Unchanged;

   procedure Reinstall_Listing
     (Model          : in out Files.Model.Window_Model;
      Items          : Files.Items.Item_Vectors.Vector;
      Signature      : Files.File_System_Types.Directory_Signature;
      Recent         : Boolean := False;
      Searched       : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Query          : String := "";
      New_Results    : Boolean := False;
      Select_Path    : String := "";
      Select_Name    : String := "";
      Keep_Selection : Boolean := True;
      Fresh_Details  : Boolean := False;
      Owe_Thumbnails : Boolean := False;
      Show_Hidden    : Boolean;
      Error_Line     : String := "") is separate;

   function Search_View
     (Root     : String;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope;
      Settings : Files.Settings.Settings_Model;
      Report   : access procedure (Found : Files.Items.Item_Vectors.Vector) := null)
      return Files.File_System.Search.Folder_Search_Result
   is
      use type Files.Preference_Types.Color_Label;
      Asked : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse (Query);
      Word  : constant String := To_String (Asked.Label);
      Note  : constant String := To_String (Asked.Note);
      Label : constant Files.Preference_Types.Color_Label :=
        (if Word = "" then Files.Preference_Types.No_Label else Files.Label_Names.Named (Word));
      Index : constant Files.Settings.Path_References.Path_Index :=
        (if Label = Files.Preference_Types.No_Label and then Note = "" then (others => <>)
         else Files.Settings.Path_References.Index_Paths
           (Settings, Files.Settings.Path_References.Folding_In (Root)));

      function Labelled (Path : String) return Boolean is
        ((Word = ""
          or else (Label /= Files.Preference_Types.No_Label
                   and then Files.Settings.Path_References.Label_Of (Index, Path) = Label))
         and then
           (Note = ""
            or else Ada.Strings.Fixed.Index
              (Files.Text_Case.Fold_Case (Files.Settings.Path_References.Note_Of (Index, Path)), Note) > 0));
   begin
      return Files.File_System.Search.Search_Folder
        (Root, Query, Scope, Files.Settings.Classification_Of (Settings),
         Files.Settings.Listing_Options_Of (Settings), Labelled'Access, Report);
   end Search_View;

   function Answers_View
     (Model            : Files.Model.Window_Model;
      Settings         : Files.Settings.Settings_Model;
      Root             : String;
      Recent           : Boolean;
      Context_Revision : Natural;
      Read_Settings    : Files.Settings.Settings_Model;
      Searched         : Files.UI_Types.Search_Scope;
      Query            : String) return Boolean
   is
      use type Files.UI_Types.Search_Scope;
   begin
      return Root = Files.Model.Current_Path (Model)
        and then Recent = Files.Model.Recent.In_Recent_View (Model)
        and then Context_Revision = Files.Model.Listing_Revision (Model)
        and then Files.Settings.Same_Listing (Read_Settings, Settings, Recent)
        --  A search answers its query in its scope, while the window still
        --  shows those results.
        and then
          (Searched = Files.UI_Types.Filter_Here
           or else (Files.Model.Filtering.Search_Results_Are_Active (Model)
                    and then Files.Model.Filtering.Search_Scope_Of (Model) = Searched
                    and then Files.Model.Filtering.Search_Query (Model) = Query));
   end Answers_View;

   procedure Publish_Batch
     (Directory : String;
      Index     : Positive;
      Items     : Files.Items.Item_Vectors.Vector)
   is
      Batch : constant Outcome := (Success => True, Items => Items, others => <>);

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         Write_Outcome (Stream, Batch);
      end Write;
   begin
      Files.Jobs.Records.Publish_Result (Directory, Write'Access, Batch_Name (Index));
   end Publish_Batch;

   --  Add the batches a running search has published to the results shown.
   procedure Take_Batches (Model : in out Files.Model.Window_Model; Job : Files.Jobs.Process.Session) is
      function Next return String is
        (Files.Jobs.Process.Path (Job, Batch_Name (Files.Model.Filtering.Batches_Added (Model) + 1)));
      Found : Files.Items.Item_Vectors.Vector;
   begin
      while Files.IO.Fs_Primitives.File_Exists (Next) loop
         Found := Read_Outcome (Next).Items;
         Files.Model.Filtering.Add_Found (Model, Found);
      end loop;
   end Take_Batches;

   function Advance
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Boolean is separate;

   procedure Stop_Search (Model : in out Files.Model.Window_Model) is
      Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Refresh (Model);
   begin
      if not Files.Model.Filtering.Search_Is_Running (Model) then
         return;
      end if;
      begin
         Take_Batches (Model, Job);
      exception
         when Failure : others =>
            Files.Diagnostics.Note (Failure, "Files.Refresh");
      end;
      Cancel (Model);
      Files.Model.Filtering.Note_Search_Stopped (Model);
      if Files.Model.Last_Error_Key (Model) = ""
        or else Files.File_System.Search.Is_Notice (Files.Model.Last_Error_Key (Model))
      then
         Files.Model.Set_Error (Model, "search.stopped");
      end if;
   end Stop_Search;

   function Start_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Scope    : Files.UI_Types.Tree_Search_Scope) return Files.Operation_Results.Operation_Result is separate;

   procedure Run_Helper (Directory : String) is separate;

   function Read_View
     (Root     : String;
      Query    : String;
      Searched : Files.UI_Types.Search_Scope;
      Recent   : Boolean;
      Settings : Files.Settings.Settings_Model;
      Previous : Files.File_System_Types.Directory_Signature;
      Folder   : Folder_Read;
      Force    : Boolean := True)
      return View_Read is separate;

   procedure Ensure_Selected_Item_Extra
     (Model       : in out Files.Model.Window_Model;
      Show_Hidden : Boolean) is
   begin
      if not Files.Model.Jobs.Background_Transfers (Model)
        and then Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model)
      then
         declare
            Item : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
         begin
            Files.Model.Info_Pane.Set_Selected_Item_Extra
              (Model,
               Files.File_System.Extra_Info_Of
                 (To_String (Item.Full_Path), Item.Kind, To_String (Item.Filetype), Show_Hidden));
         end;
      end if;
   end Ensure_Selected_Item_Extra;

   function Load_Recent_Items (Settings : Files.Settings.Settings_Model) return Files.Items.Item_Vectors.Vector is
      Classes : constant Files.File_Types.Classification := Files.Settings.Classification_Of (Settings);
      Items   : Files.Items.Item_Vectors.Vector;
   begin
      for Path of Files.Settings.Path_References.Recent_Paths (Settings) loop
         declare
            Loaded : constant Files.File_System.Item_Load_Result :=
              Files.File_System.Load_Item (To_String (Path), Classes);
         begin
            if Loaded.Success then
               Items.Append (Loaded.Item);
            end if;
         end;
      end loop;
      return Items;
   end Load_Recent_Items;

end Files.Refresh;
