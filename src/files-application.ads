with Files.Model.Tabs;
with Files.Session;
with Files.Rendering.Layouts;
with Ada.Command_Line;
with Ada.Containers.Vectors;

with Files.Model;
with Files.Settings;
with Files.Types;

--  Application startup, command-line path resolution, and window model creation.
package Files.Application is
   subtype UString is Files.Types.UString;
   package String_Vectors renames Files.Types.String_Vectors;

   --  Identifies one files window to its off-thread readers
   --  (Files.Application.Background_Slots) and to the screen reader
   --  (Guikit.Accessibility.Session, as a Window_Id); 0 is no window.
   type Window_Key is new Natural;

   --  A key no other window has had: each window takes one as it opens and
   --  keeps it until it is released.
   --
   --  @return The new key.
   function New_Window_Key return Window_Key;

   --  Whether an off-thread reader (a Background_Slots worker: the tree's
   --  child reads, the info pane's details, Quick Look's decode) is inside a
   --  read now. Its task is a library task the process waits for at its end,
   --  and a read stuck in the host (a folder on a hung network mount) has no
   --  bound, so the process ends at once instead (Ends_At_Once).
   --
   --  @return True while any reader is reading.
   function Readers_At_Work return Boolean;

   --  Whether the process must end at once rather than wait for its tasks:
   --  the orphan reaper or the process helper did not stop, or a reader is
   --  still inside a read.
   --
   --  @param Reaped The reaper stopped.
   --  @param Stopped The process helper stopped.
   --  @param Reading A reader is inside a read (Readers_At_Work).
   --  @return True when waiting for the tasks could take without bound.
   function Ends_At_Once (Reaped, Stopped, Reading : Boolean) return Boolean is
     (not Reaped or else not Stopped or else Reading);

   type Startup_Window is record
      Path  : UString;
      Title : UString;
      Model : Files.Model.Window_Model;
      --  A restored session (Files.Session): its tabs, this window's own
      --  first, and which of them was shown.
      Restore_Tabs   : Files.Model.Tabs.Kept_Vectors.Vector;
      Restore_Active : Natural := 0;
      --  Split when it ended: the right pane's tabs, the shown one among
      --  them, and whether that pane was the one in use.
      Restore_Pane         : Files.Model.Tabs.Kept_Vectors.Vector;
      Restore_Pane_Active  : Positive := 1;
      Restore_Pane_Focused : Boolean := False;
      --  The tabs closed in it, to open again.
      Restore_Closed       : Files.Session.Closed_Vectors.Vector;
      --  The saved search it opens with (Search_Option); "" for none.
      Search               : UString;
   end record;

   package Window_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Startup_Window);

   type Startup_Error is record
      Input_Path : UString;
      Error_Key  : UString;
   end record;

   package Error_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Startup_Error);

   type Startup_Result is record
      Windows : Window_Vectors.Vector;
      Errors  : Error_Vectors.Vector;
      Settings : Files.Settings.Settings_Model;
      Settings_Path : UString;
   end record;

   --  A browser window's model opened on a folder, with what the host can
   --  do sampled and the saved view applied: what a new window or tab
   --  starts from.
   --
   --  @param Window The window's model, path and title, when Opened.
   --  @param Settings The settings in force.
   --  @param Path The folder to show.
   --  @param Opened False when the folder could not be opened; the error is
   --    on the model.
   procedure Open_Folder_Window
     (Window   : out Startup_Window;
      Settings : Files.Settings.Settings_Model;
      Path     : String;
      Opened   : out Boolean);

   type Run_Mode is
     (Desktop_Run,
      Headless_Smoke_Run,
      Live_Smoke_Run,
      Version_Run,
      Help_Run,
      Homepage_Run);

   --  What opens a saved search, by the name that follows, on the command
   --  line (its entry in the menu of the program's icon).
   Search_Option : constant String := "--search=";

   type Run_Configuration is record
      Mode  : Run_Mode := Desktop_Run;
      Paths : String_Vectors.Vector;
      Settings_Path : UString;
      --  --new-window: a window of its own, not the last session's.
      New_Window : Boolean := False;
      --  The saved search a window of its own opens with; "" for none.
      Search : UString;
      Valid : Boolean := True;
      Error_Key : UString;
      Error_Argument : UString;
   end record;

   --  Run the application entry point using process command-line arguments.
   --
   --  The selected run mode may print help, execute smoke checks, or open
   --  desktop windows after resolving startup paths and settings.
   --  @return Success only when the selected mode completes without errors.
   function Run return Ada.Command_Line.Exit_Status;

private

   --  How many readers are inside a read: Background_Slots' workers count
   --  themselves in and out around each read.
   protected Reader_Work is
      procedure Start_Read;
      procedure End_Read;
      function Busy return Boolean;
   private
      Reading : Natural := 0;
   end Reader_Work;

   --  Return the current user's home directory using platform environment variables.
   --
   --  @return Home directory path, or the current directory as a fallback.
   function Home_Directory return String;

   --  Parse application command-line arguments into runtime mode and paths.
   --
   --  Recognized flags are consumed before a -- terminator. Unknown options
   --  and missing settings values make the configuration invalid; a pathname
   --  beginning with a dash must follow --.
   --
   --  @param Arguments Raw command-line arguments.
   --  @return Parsed runtime mode and path arguments.
   function Parse_Run_Configuration
     (Arguments : String_Vectors.Vector)
      return Run_Configuration;

   --  Return localized command-line help text for the files executable.
   --
   --  @param Locale Requested locale identifier.
   --  @return Newline-separated command-line help text.
   function Help_Text
     (Locale : String := "en")
      return String;

   --  Return command-line version text for the files executable.
   --
   --  @return Crate name and version from generated Alire configuration.
   function Version_Text return String;

   --  Load startup settings and resolve command-line paths into window models.
   --
   --  Invalid existing settings files are reported as startup errors and default
   --  settings are used to continue resolving requested windows.
   --
   --  @param Arguments Command-line arguments as paths.
   --  @param Settings_Path Explicit settings path, or empty to use configured path.
   --  @param Restore With no folder named, open the windows and tabs files
   --    last ended with (Files.Session), taking them, when there were more
   --    than one window or tab.
   --  @return Startup windows and recoverable startup errors.
   function Resolve_Startup
     (Arguments     : String_Vectors.Vector;
      Settings_Path : String := "";
      Restore       : Boolean := False)
      return Startup_Result;

   --  Resolve command-line paths into one window model per valid directory.
   --
   --  @param Arguments Command-line arguments as paths.
   --  @param Settings Settings used for loading and view defaults.
   --  @return Startup windows and recoverable startup errors.
   function Resolve_Startup_Paths
     (Arguments : String_Vectors.Vector;
      Settings  : Files.Settings.Settings_Model)
      return Startup_Result;

   --  Format startup windows and recoverable errors as localized status text.
   --
   --  @param Result Startup result to format.
   --  @param Locale Requested locale identifier.
   --  @return Newline-separated startup status text.
   function Startup_Report
     (Result : Startup_Result;
      Locale : String := "en")
      return String;

   --  Format a localized desktop startup error from a diagnostic key.
   --
   --  @param Error_Key Diagnostic key raised by the desktop window layer.
   --  @param Locale Requested locale identifier.
   --  @return Localized desktop startup error text.
   function Desktop_Error_Report
     (Error_Key : String;
      Locale    : String := "en")
      return String;

   --  Build a backend-neutral runtime smoke report for resolved windows.
   --
   --  This exercises snapshot construction, frame commands, text glyph
   --  generation, and Vulkan submission batching without opening native
   --  windows or touching the filesystem.
   --
   --  @param Result Startup result to smoke-test.
   --  @param Width Frame width in pixels.
   --  @param Height Frame height in pixels.
   --  @param Locale Requested locale identifier.
   --  @return Newline-separated smoke-test status text.
   function Runtime_Smoke_Report
     (Result : Startup_Result;
      Width  : Natural := Files.Rendering.Layouts.Default_Window_Width;
      Height : Natural := Files.Rendering.Layouts.Default_Window_Height;
      Locale : String := "en")
      return String;

end Files.Application;
