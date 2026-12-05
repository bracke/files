with Files.Desktop_Applications;
with Files.Model;
with Files.Settings;
with Guikit.Input;
with Files.Types;

--  Opening items: the open actions settings choose, Open With, and a
--  terminal.
package Files.Operations.Opening is

   --  Open the selected item using directory navigation or configured file action execution.
   --
   --  @param Model Window model to inspect and possibly navigate.
   --  @param Settings Settings model used for directory loading and open-action lookup.
   --  @param Modifiers Active modifier keys for file open-action lookup.
   --  @return Structured operation result.
   function Open_Selected
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Operation_Result;

   --  Launch a terminal emulator with its working directory set to the model's
   --  current directory. The terminal is spawned fully detached, mirroring the
   --  "Open With" launch policy.
   --
   --  @param Model Window model providing the current directory.
   --  @return Structured operation result; failed when no terminal was launched.
   function Open_Terminal
     (Model : in out Files.Model.Window_Model)
      return Operation_Result;

   --  Open Targets with App (Open With), all its launches started or none; an App
   --  that runs in a terminal (Terminal=true) is started inside the one Open
   --  Terminal would open, and fails when there is none.
   --
   --  @param Model Window model whose error line and recent list follow.
   --  @param App The application chosen.
   --  @param Targets The paths to open.
   --  @return Action_Executed for the first launch, or Failed with the launch
   --    and path that failed and why; Failed with "error.terminal.unavailable"
   --    when App needs a terminal no host one can run.
   function Launch_Application
     (Model   : in out Files.Model.Window_Model;
      App     : Files.Desktop_Applications.Application;
      Targets : Files.Types.String_Vectors.Vector)
      return Operation_Result;

   --  Open the command palette as the Open With picker for the selection,
   --  listing the applications installed now.
   --
   --  @param Model Window model to update.
   procedure Begin_Open_With (Model : in out Files.Model.Window_Model);

private

   --  Check an open action's effective executable using the same host-aware
   --  PATH and executable-file policy used immediately before spawning it.
   --
   --  @param Action Open action to preflight.
   --  @return True when its executable (or explicit shell) is available.
   function Open_Action_Executable_Is_Available
     (Action : Files.Settings.Open_Action)
      return Boolean;

   --  Spawn an open action's executable, optionally detached.
   --
   --  When Detach is True the process is started through Hostkit.Process.Launch and
   --  we do not wait for it: the application a user opens a file in may run for hours.
   --  There is therefore no exit status -- Exit_Status stays -1 -- and the result
   --  says only whether the launch began. This is the path the "Open With" picker
   --  and the system-default opener use.
   --
   --  When Detach is False the process is run to completion and its exit status is
   --  reported, which is what a caller wants from a short-lived helper.
   --
   --  On failure, Failure_Key says why a launch did not start when there is
   --  more to say than that it failed.
   --
   --  @param Action Open action describing the executable and arguments.
   --  @param Exit_Status Exit status, or -1 when none was awaited or none started.
   --  @param Failure_Key On failure, the error key to show: error.open.path_too_long
   --    when the system opener cannot take the path (Windows, past 259
   --    characters with no short name), else empty for the caller's own.
   --  @param Detach Whether to launch the process without waiting for it.
   --  @return True when the process ran successfully, or (detached) was started.
   function Execute_Open_Action
     (Action      : Files.Settings.Open_Action;
      Exit_Status : out Integer;
      Failure_Key : out UString;
      Detach      : Boolean := False)
      return Boolean;

   --  Start every launch of one open, all or nothing: each action's
   --  executable is checked before any starts, then each is started
   --  detached (started and let go, so no exit status is known). Once all
   --  have started, every path of Paths joins the recent list -- the same
   --  rule whether the open came from Open or from Open With. The first
   --  failure is reported on the error line and stops the rest; the paths
   --  the launches before it opened (one launch per path) join the recent
   --  list all the same, as they did open.
   --
   --  @param Model Window model whose error line and recent list follow.
   --  @param Actions The launches, in order; not empty.
   --  @param Paths The paths the open opens: Paths (I) is the one Actions (I)
   --    opens when there are as many, otherwise the first stands for all.
   --  @return Action_Executed for the first launch; Failed with the launch
   --    and path that failed and why.
   function Launch_Open_Actions
     (Model   : in out Files.Model.Window_Model;
      Actions : Files.Desktop_Applications.Open_Action_Vectors.Vector;
      Paths   : Files.Types.String_Vectors.Vector)
      return Operation_Result;

   --  The open action of every selected item, without executing any: the
   --  one way Open_Selected checks them.
   --  A single folder is a navigable target (Paths names it, Actions is
   --  empty); several items must all be files, each with an action for its
   --  type and no unsafe placeholder. The first refusal is Result, both
   --  vectors then empty.
   --
   --  @param Model Window model to inspect; its error line says a refusal.
   --  @param Settings Settings model used for open-action lookup.
   --  @param Modifiers Active modifier keys for file open-action lookup.
   --  @param Actions Each file's action, placeholders expanded, in selection order.
   --  @param Paths Each item's path, in the same order.
   --  @param Result Success (naming the first item and its action) or the refusal.
   procedure Prepare_Open_Actions
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set;
      Actions   : out Files.Desktop_Applications.Open_Action_Vectors.Vector;
      Paths     : out Files.Types.String_Vectors.Vector;
      Result    : out Operation_Result);

end Files.Operations.Opening;
