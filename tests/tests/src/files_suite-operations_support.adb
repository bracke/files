with Files.IO.Private_Directories;
with Files.Controller.Operation_Commands;
with Files.Model.Filtering;
with Files.Controller;
with Files.File_System.Permissions.Testing;
with Files.Model.Info_Pane;
with Files.Model.Jobs;
with Files.Input_Actions;
with Files.Application.Window_Polls;
with Files.File_System.Permissions;
with Files.Jobs.Process;
with Files.Refresh;
with Files.Refresh.Testing;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with Project_Tools.Files;
with GNAT.OS_Lib;
with Hostkit.Host;
with Hostkit.Process;
with Files.Application.Window_Policy;
with Files.File_System;
with Files.Interaction;
with Files.Localization;
with Hostkit.Fs;
with Hostkit.Metadata;
with Guikit.Input;
with Files_Suite.Support;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Images;
with Files_Suite.Support.Models;
with Files_Suite.Support.Disk;

package body Files_Suite.Operations_Support is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;
   use Files_Suite.Support.Images;
   use Files_Suite.Support.Timing;

   function Finish_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Files.Operation_Results.Operation_Result
   is
      Changed : Boolean;
   begin
      for Attempt in Polling loop
         Changed := Files.Refresh.Advance (Model, Settings);
         exit when not Files.Model.Filtering.Search_Is_Running (Model);
      end loop;
      pragma Unreferenced (Changed);
      Assert (not Files.Model.Filtering.Search_Is_Running (Model), "the search ends");
      return
        (Status    =>
           (if Files.Model.Filtering.Search_Was_Stopped (Model) then Files.Operation_Results.Operation_Failed
            else Files.Operation_Results.Operation_Success),
         Error_Key => Ada.Strings.Unbounded.To_Unbounded_String (Files.Model.Last_Error_Key (Model)),
         others    => <>);
   end Finish_Search;

   function Complete_Operation
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Started       : Files.Operation_Results.Operation_Result;
      Expect_Helper : Boolean := True) return Files.Operation_Results.Operation_Result
   is
      use type Files.Operation_Results.Operation_Status;
   begin
      --  The window runs every operation on its helper: a test that expects
      --  one and left background transfers off tests a path the GUI never takes.
      Assert
        (not Expect_Helper or else Files.Model.Jobs.Background_Transfers (Model),
         "background transfers are off, which the window never runs with: set them on"
         & " or pass Expect_Helper => False for a test of the in-window path");
      if Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         return Finish_Paste (Model, Settings);
      end if;
      if Files.Model.Filtering.Search_Is_Running (Model) then
         --  A search is no modal job: its finds are added until it ends.
         return Finish_Search (Model, Settings);
      end if;
      Assert
        (not Expect_Helper
         or else not Files.Model.Jobs.Background_Transfers (Model)
         or else Started.Status /= Files.Operation_Results.Operation_Success,
         "with background transfers on, as in the window, the operation ran on the window's thread"
         & " instead of starting its helper");
      return Started;
   end Complete_Operation;

   procedure Finish_In_Window
     (Model : in out Files.Model.Window_Model; Settings : in out Files.Settings.Settings_Model) is
   begin
      for Attempt in Polling loop
         Files.Controller.Advance_Foreground_Job (Model, Settings, "", Steps => 1);
         exit when not Files.Model.Jobs.Foreground_Job_Is_Active (Model);
      end loop;
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the window's job runs to its end");
   end Finish_In_Window;

   procedure Await_Item_Details (Model : in out Files.Model.Window_Model) is
   begin
      for Attempt in Polling loop
         Files.Application.Window_Polls.Poll_Selected_Item_Extra
           (Model, Files.Application.Window_Key (77));
         exit when not Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model);
      end loop;
      Assert (not Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model), "the window's poll brings the details in");
   end Await_Item_Details;

   procedure Unlock_Directory (Directory : String) is
      Unlocked : constant Files.File_System.Mutation_Result :=
        Files.File_System.Permissions.Testing.Set_Permissions (Directory, 8#755#);
      pragma Unreferenced (Unlocked);
   begin
      null;
   end Unlock_Directory;

   function Lock_Directory (Directory : String) return Boolean is
      use type GNAT.OS_Lib.File_Descriptor;
      Probe : constant String := Join (Directory, ".write-probe");
      Descriptor : GNAT.OS_Lib.File_Descriptor;
   begin
      --  Every host is asked: the probe below says where a mode does not
      --  stop a write (Windows), and the refusal's mapping is host code
      --  worth proving on macOS too.
      if (Hostkit.Metadata.Mode_Bits_Are_Native and then Hostkit.Host.Is_Elevated)
        or else not Files.File_System.Permissions.Testing.Set_Permissions (Directory, 8#555#).Success
      then
         return False;
      end if;
      Descriptor := GNAT.OS_Lib.Create_New_File (Probe, GNAT.OS_Lib.Binary);
      if Descriptor = GNAT.OS_Lib.Invalid_FD then
         return True;
      end if;
      GNAT.OS_Lib.Close (Descriptor);
      Unlock_Directory (Directory);
      Ada.Directories.Delete_File (Probe);
      return False;
   end Lock_Directory;

   procedure With_Trash_Environment (Check : not null access procedure) is separate;

   function Detail_Value (Key : String; Name : String; Value : String) return String is separate;

   function Detail_Localized_Value (Key : String; Name : String; Value_Key : String) return String is separate;

   function Detail_Lines_Encoding (Key : String; Lines : String; Encoding_Key : String) return String is separate;

   procedure Write_Info_Metadata_Fixtures is separate;

   procedure With_Desktop_Application_Fixture (Check : not null access procedure) is separate;

   function Find_Application
     (Apps : Files.Desktop_Applications.Application_Vectors.Vector;
      Name : String)
      return Files.Desktop_Applications.Application is separate;

   procedure Create_Abandoned_Transport (Report : String; Path : out Files.Types.UString) is separate;

   procedure Use_Private_Temp (Environment : in out Files_Suite.Support.Guards.Environment_Guard) is
      Temp : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "private-temp");
   begin
      if not Ada.Directories.Exists (Files_Suite.Support.Disk.Root) then
         Ada.Directories.Create_Path (Files_Suite.Support.Disk.Root);
      end if;
      if not Ada.Directories.Exists (Temp) then
         Files.IO.Private_Directories.Create (Temp);
      end if;
      Files_Suite.Support.Guards.Save (Environment, "TMPDIR");
      Files_Suite.Support.Guards.Save (Environment, "TMP");
      Files_Suite.Support.Guards.Save (Environment, "TEMP");
      Ada.Environment_Variables.Set ("TMPDIR", Temp);
      Ada.Environment_Variables.Set ("TMP", Temp);
      Ada.Environment_Variables.Set ("TEMP", Temp);
   end Use_Private_Temp;

   function Nul_Name return String is ("bad" & Character'Val (0) & "name.txt");
   function Tab_Name return String is ("bad" & Character'Val (9) & "name.txt");
   function C1_Name return String is ("bad" & Character'Val (133) & "name.txt");
   function Encoded_C1_Name return String is ("bad" & Byte (16#C2#) & Byte (16#85#) & "name.txt");
   function Truncated_UTF8_Name return String is ("bad" & Byte (16#E2#) & Byte (16#82#) & "name.txt");
   function Overlong_UTF8_Name return String is ("bad" & Byte (16#C0#) & Byte (16#AF#) & "name.txt");
   function NBSP_Name return String is
     (Files.Application.Window_Policy.Text_Input_Bytes (Wide_Wide_Character'Val (16#00A0#)));
   function Ideographic_Space_Name return String is
     (Files.Application.Window_Policy.Text_Input_Bytes (Wide_Wide_Character'Val (16#3000#)));
   function Trailing_NBSP_Name return String is ("trailing-nbsp" & NBSP_Name);
   function Trailing_Ideographic_Name return String is ("trailing-wide" & Ideographic_Space_Name);

   function Background_Read (Model : Files.Model.Window_Model) return Boolean is
     (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)));

   --  Collect the model's background read as the window's poll does,
   --  asserting it ends, whether it landed or was dropped.
   procedure Collect_View
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Applied  : out Boolean) is
   begin
      Applied := False;
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Applied := Files.Refresh.Advance (Model, Settings) or else Applied;
         exit when not Background_Read (Model);
      end loop;
      Assert (not Background_Read (Model),
              "the operation's reload completes");
   end Collect_View;

   procedure Await_View
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Applied  : out Boolean)
   is
      --  A read Advance drops unshown (found stale and owed again, or
      --  cancelled) moves the count: it must not pass for one that landed,
      --  whatever was owed before.
      Dropped_Before : constant Natural := Files.Refresh.Testing.Dropped_Reads;
      --  Nor a read that failed or raised: a kept error line survives it
      --  unchanged, so what the caller checks next would hold regardless.
      Failed_Before : constant Natural := Files.Refresh.Testing.Failed_Reads;
   begin
      Collect_View (Model, Settings, Applied);
      Assert (Files.Refresh.Testing.Dropped_Reads = Dropped_Before,
              "the operation's reload lands rather than being dropped as stale and owed");
      Assert (Files.Refresh.Testing.Failed_Reads = Failed_Before,
              "the operation's reload lands rather than failing");
   end Await_View;

   procedure Await_Scheduled_Read
     (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model; What : String) is
   begin
      --  Awaiting nothing proves nothing: what the caller checks next
      --  depends on this read.
      Assert (Background_Read (Model), What & ": the operation schedules a background read");
      Await_View (Model, Settings);
   end Await_Scheduled_Read;

   procedure Await_Replaced
     (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model; What : String)
   is
      Applied : Boolean;
   begin
      Await_View (Model, Settings, Applied);
      Assert (Applied, What & ": the read lands and replaces the listing");
   end Await_Replaced;

   procedure Await_View (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model) is
      Applied : Boolean;
   begin
      Await_View (Model, Settings, Applied);
      pragma Unreferenced (Applied);
   end Await_View;

   procedure Await_Refresh_Ready (Model : Files.Model.Window_Model; What : String) is
      Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Refresh (Model);
      Finished, Cancelled : Boolean;
   begin
      for Attempt in Polling loop
         Files.Jobs.Process.Poll (Job, Finished, Cancelled);
         exit when Finished;
      end loop;
      Assert (Finished and then not Cancelled, What);
   end Await_Refresh_Ready;

   procedure Await_Refresh_Applied
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Expected : Boolean;
      What     : String)
   is
      Applied : Boolean := False;
   begin
      --  A read expected not to replace the listing may be one the test
      --  makes stale on purpose: only one expected to land must land.
      if Expected then
         Await_View (Model, Settings, Applied);
      else
         Collect_View (Model, Settings, Applied);
      end if;
      Assert (not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)), What & ": the read ends");
      Files_Suite.Support.Assert_Equal (Applied, Expected, What);
   end Await_Refresh_Applied;

   function Is_Owner_Only (Path : String) return Boolean is
      Mode  : constant Natural := Mode_Of (Path);
      Owner : constant Natural := (Mode / 8#100#) mod 8;
   begin
      if not Hostkit.Metadata.Mode_Bits_Are_Native then
         return not Hostkit.Fs.Directory_Accessible_By_Others (Path);
      end if;
      return Owner in 6 | 7 and then Mode mod 8#100# = 0;
   end Is_Owner_Only;

   function Mode_Of (Path : String; With_Special_Bits : Boolean := False) return Natural is
      Available : Boolean := False;
      Bits      : constant Natural := Files.File_System.Permissions.Permission_Bits_Of (Path, Available);
   begin
      Assert (Available, "permission bits are readable for " & Path);
      return (if With_Special_Bits then Bits else Bits mod 8#1000#);
   end Mode_Of;

   procedure Confirm_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model)
   is
      IR : Files.Interaction.Interaction_Result;
   begin
      Files.Interaction.Apply_Input_Action
        (Model             => Model,
         Settings          => Settings,
         Settings_Path     => "",
         Action            => (Kind => Files.Input_Actions.Tree_Pick_Confirm_Input_Action),
         Modifiers         => Guikit.Input.No_Modifiers,
         Result            => IR);
   end Confirm_Pick;

   procedure Finish_Background_Operation
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Step     : in out Files.Operation_Results.Operation_Result) is
   begin
      if Files.Model.Filtering.Search_Is_Running (Model) then
         Step := Finish_Search (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "the search ends");
         return;
      end if;
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model),
              "a long operation returns with its progress overlay open");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model),
              "the UI collects the helper result without blocking");
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Success,
         "the background operation completes successfully");
   end Finish_Background_Operation;

   procedure Search_In_Background
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope := Files.UI_Types.Search_Names)
   is
      use type Files.Operation_Results.Operation_Status;
      Step : Files.Operation_Results.Operation_Result;
   begin
      AUnit.Assertions.Assert
        (Files.Model.Jobs.Background_Transfers (Model), "the window searches in the background, as a window does");
      Files.Model.Filtering.Set_Filter (Model, Query);
      Step := Complete_Operation
        (Model, Settings, Files.Controller.Operation_Commands.Run_Search (Model, Settings, Scope));
      AUnit.Assertions.Assert
        (Step.Status = Files.Operation_Results.Operation_Success
         and then Files.Model.Filtering.Search_Results_Are_Active (Model),
         "the search for " & Query & " is shown");
   end Search_In_Background;

end Files_Suite.Operations_Support;
