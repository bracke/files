with Guikit.Startup_Report;
with Files.File_Identities;
with Files.UI_Types;
with Files.Model.Selection;
with Files.Model.Jobs;
with Files.File_System.Trash;
with Files.Model.Recent;
with Files.Jobs.Context;
with Files.Diagnostics;

with Files.File_System.Transfer;
with Files.Refresh;
with Files.IO.Fs_Primitives;
with Files.Model.Filtering;
with Files.Settings.Open_Actions;

package body Files.Operations.Support is
   use Ada.Strings.Unbounded;

   function Empty_Action return Files.Settings.Open_Action is
   begin
      return Files.Settings.Open_Actions.Make_Action ("", Files.Settings.String_Vectors.Empty_Vector);
   end Empty_Action;

   function Make_Result
     (Status      : Operation_Status;
      Error_Key   : String := "";
      Path        : String := "";
      Action      : Files.Settings.Open_Action := Empty_Action;
      Attempted   : Boolean := False;
      Found       : Boolean := False;
      Exit_Known  : Boolean := False;
      Exit_Status : Integer := 0)
      return Operation_Result is
   begin
      return
        (Status    => Status,
         Error_Key => To_Unbounded_String (Error_Key),
         Path      => To_Unbounded_String (Path),
         Action    => Action,
         Execution =>
           (Attempted         => Attempted,
            Executable_Found  => Found,
            Exit_Status_Known => Exit_Known,
            Exit_Status       => Exit_Status));
   end Make_Result;

   function Disabled
     (Model     : in out Files.Model.Window_Model;
      Error_Key : String)
      return Operation_Result is
   begin
      Files.Model.Set_Error (Model, Error_Key);
      return Make_Result (Operation_Disabled, Error_Key);
   end Disabled;

   function Failed
     (Model     : in out Files.Model.Window_Model;
      Error_Key : String;
      Path      : String := "")
      return Operation_Result is
   begin
      Files.Model.Set_Error (Model, Error_Key);
      return Make_Result (Operation_Failed, Error_Key, Path);
   end Failed;

   --  Load the folder at Path to show it: listed with Settings'
   --  classification and listing options, its new images' thumbnails left
   --  to a background listing (Load_Directory_Deferring_Thumbnails). The
   --  one load every view change and in-place reload makes.
   function Load_Folder
     (Settings : Files.Settings.Settings_Model;
      Path     : String)
      return Files.File_System.Directory_Load_Result;

   --  What every folder loaded to show in a view moved to it ends with,
   --  once Load_And_Show's caller installed Load's items: the trash flag
   --  settled, then the listing settled as every listing shown is
   --  (Files.Refresh.Settle_Listed): the signature the watch compares with
   --  stored, the images still lacking a thumbnail owed to a background
   --  listing (which the window's poll pays through
   --  Files.Refresh.Resume_Owed, so nothing waits on decoding), the error
   --  line cleared and the selected item's details read. A folder read
   --  again in place goes through Files.Refresh.Reinstall_Listing instead,
   --  which keeps the place in it and ends the same way.
   procedure Show_Loaded_Folder
     (Model       : in out Files.Model.Window_Model;
      Load        : Files.File_System.Directory_Load_Result;
      Show_Hidden : Boolean);

   --  Whether Reload_Current_Directory hands the reload to a background
   --  read (which keeps the error set before it) rather than reloading
   --  here (which clears it): in a window, whose transfers run in helpers.
   --  Search results are searched again either way (Files.Refresh.Start's
   --  Search_Again), never replaced by the folder's listing.
   function Reloads_In_Background (Model : Files.Model.Window_Model) return Boolean is
     (Files.Model.Jobs.Background_Transfers (Model));

   function Reload_Current_Directory
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Select_Name : String := "";
      Preserve_Selection : Boolean := False;
      Select_Path : String := "")
      return Operation_Result
   is
   begin
      if Reloads_In_Background (Model) then
         --  Search results are searched again there, not here: a search
         --  may read every file below the folder.
         return Files.Refresh.Start
           (Model, Settings, Force => True, Select_Name => Select_Name, Select_Path => Select_Path,
            Search_Again => True, Shown_Only => not Preserve_Selection);
      end if;
      if Files.Model.Filtering.Search_Was_Stopped (Model) then
         --  An operation's helper told to leave the results to the window
         --  (which reads them again in the background): only the item the
         --  operation made is added, for the window to select.
         if Select_Path /= "" then
            declare
               Made  : constant Files.File_System.Item_Load_Result :=
                 Files.File_System.Load_Item (Select_Path, Files.Settings.Classification_Of (Settings));
               Shown : Boolean := False;
            begin
               if Made.Success then
                  Files.Model.Filtering.Add_Found (Model, [Made.Item]);
                  Shown := Files.Model.Selection.Select_By_Path (Model, Select_Path);
               end if;
               pragma Unreferenced (Shown);
            end;
         end if;
         return Make_Result (Operation_Success, Path => Files.Model.Current_Path (Model));
      end if;
      Reload_In_Place :
      declare
         use type Files.UI_Types.Search_Scope;
         --  The Recent view has no backing directory (Current_Path is
         --  empty): it is rebuilt from the recorded recent paths
         --  (Load_Recent_Items), not loaded. Search results have no folder
         --  listing to reload: the search runs again, so what the
         --  operation changed shows among them and they stay shown.
         Recent   : constant Boolean := Files.Model.Recent.In_Recent_View (Model);
         Searched : constant Files.UI_Types.Search_Scope :=
           (if not Recent and then Files.Model.Filtering.Search_Results_Are_Active (Model)
            then Files.Model.Filtering.Search_Scope_Of (Model)
            else Files.UI_Types.Filter_Here);
         Root : constant String := Files.Model.Current_Path (Model);
         --  A reload runs after every operation: it must not decode each
         --  new image while the UI waits, as no folder shown does.
         Read : constant Files.Refresh.View_Read :=
           Files.Refresh.Read_View
             (Root     => Root,
              Query    => Files.Model.Filtering.Search_Query (Model),
              Searched => Searched,
              Recent   => Recent,
              Settings => Settings,
              Previous => Files.Model.Directory_Signature_Of (Model),
              Folder   => Files.Refresh.Load_Deferring_Thumbnails);
      begin
         if not Read.Success then
            return Failed (Model, To_String (Read.Error_Key), Root);
         end if;
         --  Search results keep their selection where it still is.
         Files.Refresh.Reinstall_Listing
           (Model, Read.Items, Read.Signature,
            Recent         => Recent,
            Searched       => Searched,
            Query          => Files.Model.Filtering.Search_Query (Model),
            Select_Path    => Select_Path,
            Select_Name    => Select_Name,
            Keep_Selection => Preserve_Selection or else Searched /= Files.UI_Types.Filter_Here,
            Owe_Thumbnails => not Recent and then Searched = Files.UI_Types.Filter_Here,
            Show_Hidden    => Settings.Show_Hidden_Files,
            Error_Line     => To_String (Read.Notice));
         return Make_Result (Operation_Success, Path => Root);
      end Reload_In_Place;
   end Reload_Current_Directory;

   function Batch_Failed
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Error_Key  : String;
      Directory  : String;
      Wrote_Some : Boolean)
      return Operation_Result is
   begin
      if Wrote_Some then
         Reload_With_Error (Model, Settings, Error_Key);
      else
         Files.Model.Set_Error (Model, Error_Key);
      end if;
      return Make_Result (Operation_Failed, Error_Key, Directory);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Operations.Support");
         return Failed (Model, Error_Key, Directory);
   end Batch_Failed;

   function Reload_Saying
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Error_Key   : String;
      Path        : String := "";
      Select_Name : String := "";
      Select_Path : String := "";
      Notice_Key  : String := "";
      Preserve_Selection : Boolean := False)
      return Operation_Result
   is
      Reload : Operation_Result;

      procedure Say is
      begin
         Files.Model.Set_Error (Model, Error_Key, Path);
         if Notice_Key /= "" then
            Files.Model.Set_Error_Notice (Model, Notice_Key);
         end if;
      end Say;
   begin
      Say;
      Reload := Reload_Current_Directory
        (Model, Settings, Select_Name, Preserve_Selection => Preserve_Selection, Select_Path => Select_Path);
      if Reload.Status = Operation_Success and then not Reloads_In_Background (Model) and then Error_Key /= "" then
         Say;
      end if;
      return Reload;
   end Reload_Saying;

   function Reload_Then_Succeed
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Result_Path : String;
      Error_Key   : String := "";
      Select_Name : String := "";
      Select_Path : String := "")
      return Operation_Result
   is
      Reload : constant Operation_Result :=
        Reload_Saying (Model, Settings, Error_Key, Select_Name => Select_Name, Select_Path => Select_Path);
   begin
      if Reload.Status /= Operation_Success then
         return Reload;
      end if;
      return Make_Result (Operation_Success, Path => Result_Path);
   end Reload_Then_Succeed;

   procedure Reload_With_Error
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Error_Key : String;
      Path : String := "";
      Notice_Key : String := "")
   is
      Reload : constant Operation_Result :=
        Reload_Saying (Model, Settings, Error_Key, Path, Notice_Key => Notice_Key);
   begin
      --  The operation's error wins even over a reload done here that
      --  failed (Reload_Saying says it again only after one that worked).
      if Reload.Status /= Operation_Success and then not Reloads_In_Background (Model) then
         Files.Model.Set_Error (Model, Error_Key, Path);
         if Notice_Key /= "" then
            Files.Model.Set_Error_Notice (Model, Notice_Key);
         end if;
      end if;
   end Reload_With_Error;

   function Load_Folder
     (Settings : Files.Settings.Settings_Model;
      Path     : String)
      return Files.File_System.Directory_Load_Result is
     (Files.File_System.Load_Directory_Deferring_Thumbnails
        (Path, Files.Settings.Classification_Of (Settings), Files.Settings.Listing_Options_Of (Settings)));

   procedure Show_Loaded_Folder
     (Model       : in out Files.Model.Window_Model;
      Load        : Files.File_System.Directory_Load_Result;
      Show_Hidden : Boolean) is
   begin
      Settle_Current_Is_Trash (Model);
      Files.Refresh.Settle_Listed
        (Model, Load.Items, Load.Signature,
         Owe_Thumbnails => True,
         Error_Line     => "",
         Show_Hidden    => Show_Hidden);
   end Show_Loaded_Folder;

   function Load_And_Show
     (Model       : in out Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model;
      Path        : String;
      Install     : not null access procedure
        (Model : in out Files.Model.Window_Model;
         Load  : Files.File_System.Directory_Load_Result);
      Say_Failure : Boolean := True)
      return Operation_Result
   is
      Load : constant Files.File_System.Directory_Load_Result := Load_Folder (Settings, Path);
   begin
      Guikit.Startup_Report.Mark ("folder_read");
      if not Load.Success then
         if Say_Failure then
            Files.Model.Set_Error (Model, To_String (Load.Error_Key));
         end if;
         return Make_Result (Operation_Failed, To_String (Load.Error_Key), Path);
      end if;
      Install (Model, Load);
      Guikit.Startup_Report.Mark ("folder_installed");
      Show_Loaded_Folder (Model, Load, Settings.Show_Hidden_Files);
      Guikit.Startup_Report.Mark ("folder_shown");
      return Make_Result (Operation_Navigated, Path => To_String (Load.Path));
   end Load_And_Show;

   function Publish_Staged
     (Staged   : String;
      Target   : String;
      Identity : out Ada.Strings.Unbounded.Unbounded_String;
      Revision : out Ada.Strings.Unbounded.Unbounded_String)
      return Boolean renames Files.File_System.Transfer.Publish_Staged;

   procedure Discard_Stage (Stage : String) is
   begin
      if not Files.Jobs.Context.Discard_Stage (Stage) then
         Files.Diagnostics.Trace ("Files.Operations", "stage_discard_failed=" & Stage);
      end if;
   end Discard_Stage;

   function Is_Trash_Child (Path : String) return Boolean is separate;

   function Create_Entry
     (Kind               : Files.Undo.History.Undo_Create_Kind;
      Source, Dest       : String;
      Batch              : Files.Jobs.Copy_Context.Session;
      Identity, Revision : out Files.Types.UString)
      return Files.File_System.Mutation_Result
   is
      Made : Files.File_System.Mutation_Result;
   begin
      Identity := Ada.Strings.Unbounded.Null_Unbounded_String;
      Revision := Ada.Strings.Unbounded.Null_Unbounded_String;
      case Kind is
         when Files.Undo.History.Create_Copy =>
            return Files.File_System.Transfer.Copy_Tree (Source, Dest, Identity, Revision, Batch);
         when Files.Undo.History.Create_Symbolic_Link =>
            Made := Files.File_System.Create_Symbolic_Link (Source, Dest);
         when Files.Undo.History.Create_Hard_Link =>
            Made := Files.File_System.Create_Hard_Link (Source, Dest);
         when Files.Undo.History.Create_None =>
            return (Success => False, Error_Key => Ada.Strings.Unbounded.To_Unbounded_String ("error.link.failed"));
      end case;
      if Made.Success then
         Identity := Ada.Strings.Unbounded.To_Unbounded_String (Files.File_Identities.Token (Dest));
         if Files.Undo.History."=" (Kind, Files.Undo.History.Create_Hard_Link) then
            Revision := Ada.Strings.Unbounded.To_Unbounded_String (Files.File_System.Tree_Revision (Dest));
         end if;
      end if;
      return Made;
   end Create_Entry;

end Files.Operations.Support;
