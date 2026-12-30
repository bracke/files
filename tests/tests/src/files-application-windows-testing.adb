with Files.Diagnostics;
with Files.Diagnostics.Testing;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Real_Time;
with A11y.Hosts;
with Files.Application.Windows.Watch.Testing;
with Files.Model.Jobs;
with Files.Refresh.Testing;
package body Files.Application.Windows.Testing is

   function Live_Display_Available return Boolean renames Files.Application.Windows.Live_Display_Available;

   function Vulkan_Runtime_Available return Boolean renames Files.Application.Windows.Vulkan_Runtime_Available;

   procedure Release_Window_Jobs
     (Model : in out Files.Model.Window_Model;
      Watch : in out Files.Refresh.Watch.Watch_Session)
     renames Files.Application.Windows.Release_Window_Jobs;

   function Runtime_Capabilities return Desktop_Capabilities
     renames Files.Application.Windows.Runtime_Capabilities;

   procedure Answer_Zoom_Requests
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Window   : Files.Application.Window_Key)
   is
      Windows : Runtime_Window_Vectors.Vector;
      Runtime : Runtime_Window;
   begin
      Runtime.Key := Window;
      Runtime.Model := Model;
      Runtime.Settings := Settings;
      Windows.Append (Runtime);
      Files.Application.Windows.Answer_Zoom_Requests (Windows);
      Model := Windows.First_Element.Model;
      Settings := Windows.First_Element.Settings;
   end Answer_Zoom_Requests;

   function Answers_With_A_Failing_Window return String is
      Windows  : Runtime_Window_Vectors.Vector;
      Waiting  : Addressed_Request_Vectors.Vector;
      Answered : Ada.Strings.Unbounded.Unbounded_String;

      procedure Perform (Runtime : in out Runtime_Window; Item : A11y.Hosts.Request) is
      begin
         Ada.Strings.Unbounded.Append
           (Answered, Ada.Strings.Fixed.Trim (Runtime.Key'Image, Ada.Strings.Left) & ":"
            & Ada.Strings.Fixed.Trim (Item.Node'Image, Ada.Strings.Left) & ";");
         if Runtime.Key = 1 and then Item.Node = 1 then
            raise Program_Error with "a window's answer fails";
         end if;
      end Perform;
   begin
      for Key in Files.Application.Window_Key range 1 .. 2 loop
         declare
            Runtime : Runtime_Window;
         begin
            Runtime.Key := Key;
            Runtime.Settings := Files.Settings.Default_Settings;
            Windows.Append (Runtime);
         end;
      end loop;
      for Node in 1 .. 4 loop
         Waiting.Append
           (Addressed_Request'(Window  => (if Node mod 2 = 1 then 1 else 2),
                               Request => (Kind => A11y.Hosts.Focus_Request, Node => Node, Bounds => <>)));
      end loop;
      declare
         Failures : constant Natural := Files.Diagnostics.Event_Loop_Failures;
      begin
         begin
            Answer_Accessibility_Requests (Windows, Waiting, Perform'Access);
         exception
            when others =>
               --  A failure that escaped the window's step is this test's
               --  own too: take its count back before it is reported, so
               --  the run's event-loop gate does not fail with no link here.
               Files.Diagnostics.Testing.Forget_Event_Loop_Failures (Files.Diagnostics.Event_Loop_Failures - Failures);
               raise;
         end;
         --  The failing window's step is noted once, and the count taken
         --  back: the failure was this test's own.
         if Files.Diagnostics.Event_Loop_Failures /= Failures + 1 then
            Ada.Strings.Unbounded.Append (Answered, "noted" & Natural'Image (Files.Diagnostics.Event_Loop_Failures
                                                                             - Failures) & ";");
         end if;
         Files.Diagnostics.Testing.Forget_Event_Loop_Failures (Files.Diagnostics.Event_Loop_Failures - Failures);
      end;
      return Ada.Strings.Unbounded.To_String (Answered);
   end Answers_With_A_Failing_Window;

   --  Two windows, the first's settings Changed since they were last
   --  shared, the second showing Second with the default settings.
   function Two_Windows
     (Second  : Files.Model.Window_Model;
      Changed : Files.Settings.Settings_Model)
      return Runtime_Window_Vectors.Vector
   is
      Windows : Runtime_Window_Vectors.Vector;
   begin
      for Key in Files.Application.Window_Key range 1 .. 2 loop
         declare
            Runtime : Runtime_Window;
         begin
            Runtime.Key := Key;
            Runtime.Model := Second;
            Runtime.Settings := (if Key = 1 then Changed else Files.Settings.Default_Settings);
            --  The first window's settings moved since the last sync; the
            --  second's did not.
            Runtime.Synced_Settings_Revision :=
              (if Key = 1 then Files.Model.Settings_Revision (Second) + 1
               else Files.Model.Settings_Revision (Second));
            Windows.Append (Runtime);
         end;
      end loop;
      return Windows;
   end Two_Windows;

   function Reads_Started_Sharing
     (Second         : Files.Model.Window_Model;
      Changed        : Files.Settings.Settings_Model;
      Second_Closing : Boolean)
      return Natural
   is
      Windows : Runtime_Window_Vectors.Vector := Two_Windows (Second, Changed);
      Before  : constant Natural := Files.Refresh.Testing.Reads_Started;
      Started : Natural;
   begin
      Windows (2).Closing := Second_Closing;
      Share_Settings_From (Windows, 1);
      Started := Files.Refresh.Testing.Reads_Started - Before;
      Files.Refresh.Cancel (Windows (2).Model);
      return Started;
   end Reads_Started_Sharing;

   function Reads_Started_Ending_All
     (Second  : Files.Model.Window_Model;
      Changed : Files.Settings.Settings_Model)
      return Natural
   is
      Windows : Runtime_Window_Vectors.Vector := Two_Windows (Second, Changed);
      Before  : constant Natural := Files.Refresh.Testing.Reads_Started;
   begin
      Release_All (Windows);
      return Files.Refresh.Testing.Reads_Started - Before;
   end Reads_Started_Ending_All;

   procedure Close_Windows_Asked_To
     (Second        : Files.Model.Window_Model;
      Changed       : Files.Settings.Settings_Model;
      Reads_Started : out Natural;
      Left_Open     : out Natural)
   is
      Windows : Runtime_Window_Vectors.Vector;
      Before  : constant Natural := Files.Refresh.Testing.Reads_Started;
   begin
      --  A window that stays open: held so (Kept_Open_Key), though it has no
      --  native window to ask, and it takes the closing windows' change as an
      --  open one.
      declare
         Open : Runtime_Window;
      begin
         Open.Key := 3;
         Open.Handle := new Desktop_Window;
         Open.Model := Second;
         Open.Settings := Files.Settings.Default_Settings;
         Open.Synced_Settings_Revision := Files.Model.Settings_Revision (Second);
         Windows.Append (Open);
      end;
      for Key in Files.Application.Window_Key range 1 .. 2 loop
         declare
            Runtime : Runtime_Window;
         begin
            Runtime.Key := Key;
            --  A native window never made: the release finds it asked to close.
            Runtime.Handle := new Desktop_Window;
            Runtime.Model := Second;
            Runtime.Settings := (if Key = 2 then Changed else Files.Settings.Default_Settings);
            Runtime.Synced_Settings_Revision :=
              (if Key = 2 then Files.Model.Settings_Revision (Second) + 1
               else Files.Model.Settings_Revision (Second));
            Windows.Append (Runtime);
         end;
      end loop;
      Kept_Open_Key := 3;
      begin
         Release_Closed_Windows (Windows);
      exception
         when others =>
            Kept_Open_Key := 0;
            raise;
      end;
      Kept_Open_Key := 0;
      Reads_Started := Files.Refresh.Testing.Reads_Started - Before;
      Left_Open := Natural (Windows.Length);
      for Runtime of Windows loop
         Files.Refresh.Cancel (Runtime.Model);
      end loop;
   end Close_Windows_Asked_To;

   procedure Release_With_Column_Drag
     (Model         : Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Settings_Path : String;
      Active        : Boolean;
      Changed       : Boolean)
   is
      Runtime : Runtime_Window;
   begin
      Runtime.Handle := new Desktop_Window;
      Runtime.Model := Model;
      Runtime.Settings := Settings;
      Runtime.Settings_Path := Ada.Strings.Unbounded.To_Unbounded_String (Settings_Path);
      Runtime.Column_Resize.Active := Active;
      Runtime.Column_Resize.Changed := Changed;
      Release_Window (Runtime);
      pragma Assert (Runtime.Handle = null);
   end Release_With_Column_Drag;

   procedure Run_Put_Away_Jobs
     (Shown                : in out Files.Model.Window_Model;
      Other, Hidden        : Files.Model.Window_Model;
      Settings             : Files.Settings.Settings_Model;
      Settings_Path        : String;
      Prompt               : out Boolean;
      Finished             : out Boolean)
   is
      use type Ada.Real_Time.Time;
      Runtime : Runtime_Window;
      Limit   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);

      function Running return Boolean is
        (Files.Model.Jobs.Foreground_Job_Is_Active (Runtime.Other.Model)
         or else Files.Model.Jobs.Foreground_Job_Is_Active (Runtime.Other.Tabs (2)));

      function Wait return Duration is
         Windows : Runtime_Window_Vectors.Vector;
      begin
         Windows.Append (Runtime);
         return Event_Loop_Wait (Windows);
      end Wait;
   begin
      Runtime.Key := 4;
      Runtime.Handle := new Desktop_Window;
      Runtime.Model := Shown;
      Runtime.Settings := Settings;
      Runtime.Settings_Path := Ada.Strings.Unbounded.To_Unbounded_String (Settings_Path);
      Runtime.Split := True;
      Runtime.Other.Model := Other;
      Runtime.Other.Settings := Settings;
      Runtime.Other.Tabs.Append (Other);
      Runtime.Other.Tabs.Append (Hidden);
      Runtime.Other.Tab_Settings.Append (Settings);
      Runtime.Other.Tab_Settings.Append (Settings);
      Prompt := Wait <= Paste_Wait_Timeout;
      while Running and then Ada.Real_Time.Clock < Limit loop
         Watch.Testing.Advance_Put_Away (Runtime);
         delay 0.01;
      end loop;
      Finished := not Running;
      Shown := Runtime.Model;
      Release_Window (Runtime);
   end Run_Put_Away_Jobs;

end Files.Application.Windows.Testing;
