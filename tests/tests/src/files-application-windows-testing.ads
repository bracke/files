with Files.Model;
with Files.Refresh.Watch;
with Files.Settings;

--  What the suite reaches of Files.Application.Windows that is not part of its interface.
package Files.Application.Windows.Testing is

   --  Return whether a live desktop display appears available.
   --
   --  @return True when the environment advertises a display/session endpoint.
   function Live_Display_Available return Boolean;

   --  Return whether Vulkan support is advertised by GLFW.
   --
   --  @return True when GLFW reports Vulkan support after initialization.
   function Vulkan_Runtime_Available return Boolean;

   --  Stop a closing window's helpers without waiting for filesystem I/O
   --  (Files.Application.Windows.Release_Window_Jobs).
   --  @param Model Closing window whose transfer, operation and refresh sessions to release.
   --  @param Watch Closing window's native notification session to release.
   procedure Release_Window_Jobs
     (Model : in out Files.Model.Window_Model;
      Watch : in out Files.Refresh.Watch.Watch_Session);

   --  Return desktop runtime capabilities observable without opening a window.
   --
   --  @return Display, Vulkan, and smoke-test readiness flags.
   function Runtime_Capabilities return Desktop_Capabilities;

   --  Answer screen-reader requests for two windows (keys 1 and 2), asked
   --  in turn 1, 2, 1, 2 for nodes 1 to 4, through the event loop's
   --  per-window step (Answer_Accessibility_Requests), the first window's
   --  first answer raising: what was answered, "window:node;" in order.
   --
   --  @return The answers: "1:1;2:2;2:4;" when every request was taken
   --    and the failing window was kept from the other.
   function Answers_With_A_Failing_Window return String;

   --  Carry out the zooms a screen reader asked for
   --  (Files.Application.Windows.Answer_Zoom_Requests) in one window.
   --
   --  @param Model The window's model.
   --  @param Settings Its settings, which take the zoom.
   --  @param Window The window's key.
   procedure Answer_Zoom_Requests
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Window   : Files.Application.Window_Key);

   --  Hand two windows' settings across (Share_Settings_From): the first's,
   --  Changed since the last sync, to the second, showing Second as it is
   --  (background transfers as it has them), open or about to close.
   --
   --  @param Second The second window's model.
   --  @param Changed The settings the first window changed to.
   --  @param Second_Closing Whether the second window is about to close.
   --  @return How many background reads the sharing started.
   function Reads_Started_Sharing
     (Second         : Files.Model.Window_Model;
      Changed        : Files.Settings.Settings_Model;
      Second_Closing : Boolean)
      return Natural;

   --  Close two windows as the application ends (Release_All): the first's
   --  settings Changed since the last sync, the second showing Second.
   --
   --  @param Second The second window's model.
   --  @param Changed The settings the first window changed to.
   --  @return How many background reads closing them started.
   function Reads_Started_Ending_All
     (Second  : Files.Model.Window_Model;
      Changed : Files.Settings.Settings_Model)
      return Natural;

   --  Close two windows the loop's release finds asked to close
   --  (Release_Closed_Windows): their native windows never made, so both
   --  stand as asked to. The second's settings Changed since the last sync
   --  and it is released first; the first shows Second and only takes them.
   --  A third window, with no native window to ask, is not asked to close:
   --  it stays, showing Second, and takes the change as an open window does.
   --
   --  @param Second The first window's model.
   --  @param Changed The settings the second window changed to.
   --  @param Reads_Started How many background reads closing them started.
   --  @param Left_Open How many windows the release left in place.
   procedure Close_Windows_Asked_To
     (Second        : Files.Model.Window_Model;
      Changed       : Files.Settings.Settings_Model;
      Reads_Started : out Natural;
      Left_Open     : out Natural);

   --  Release one opened window (Release_Window, its native window never
   --  made) whose column drag stands as Active and Changed say, its
   --  settings written to Settings_Path.
   --
   --  @param Model The window's model.
   --  @param Settings The window's settings, the drag's width put in force.
   --  @param Settings_Path Where the window writes its settings.
   --  @param Active Whether a column drag is still under way.
   --  @param Changed Whether the drag's moves changed a width.
   procedure Release_With_Column_Drag
     (Model         : Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Settings_Path : String;
      Active        : Boolean;
      Changed       : Boolean);

   --  Run the folder watch's step for what is put away on a split window
   --  whose other pane shows Other, and whose hidden tab shows Hidden, until
   --  neither runs a job, or for ten seconds; then close the window.
   --
   --  @param Shown The pane in use; as it was when they ended.
   --  @param Other The other pane, running a job.
   --  @param Hidden The other pane's hidden tab, running a job.
   --  @param Settings The window's settings.
   --  @param Settings_Path Where they are saved.
   --  @param Prompt Whether the event loop waited no longer than a job asks.
   --  @param Finished Whether both jobs ended.
   procedure Run_Put_Away_Jobs
     (Shown                : in out Files.Model.Window_Model;
      Other, Hidden        : Files.Model.Window_Model;
      Settings             : Files.Settings.Settings_Model;
      Settings_Path        : String;
      Prompt               : out Boolean;
      Finished             : out Boolean);

end Files.Application.Windows.Testing;
