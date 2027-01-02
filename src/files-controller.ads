with Ada.Real_Time;
with Files.Quick_Look;
with Files.Model.Tabs;
with Files.File_System_Types;
with Files.Preference_Types;
with Files.Print_Types;
with Files.Operation_Results;
with Files.Commands;
with Files.Drop_Events;
with Files.Input_Actions;
with Files.Model;
with Files.Model.Selection;
with Files.Search_Bar;
with Files.Settings;
with Files.Sound_Types;
with Guikit.Input;
with Files.Types;
with Files.UI_Types;

--  Focus-aware input controller for command, text, palette, and filesystem operations.
package Files.Controller is

   --  What a controller entry did. Three answers ask the caller to finish the
   --  work: Controller_Needs_Settings_Path, for a settings command (Command)
   --  reached without the settings file's path, which
   --  Complete_Settings_Command then applies; Controller_Activation_Requested,
   --  for an overlay's Enter (Activation says which), which the interaction
   --  layer completes as a click on the same control does;
   --  Controller_Needs_Clipboard_Text, for Ctrl+V in a text field, which the
   --  window answers with the system clipboard's text (Paste_Text).
   type Controller_Status is
     (Controller_Ignored,
      Controller_Command_Executed,
      Controller_Selection_Moved,
      Controller_Text_Updated,
      Controller_Palette_Updated,
      Controller_Needs_Settings_Path,
      Controller_Activation_Requested,
      Controller_Needs_Clipboard_Text);

   --  An overlay's Enter, for the caller to complete: Choose_Label gives the
   --  selection the label picker's highlighted Label; Run_Menu_Row runs the
   --  context menu's highlighted row (Command).
   type Overlay_Activation is (No_Activation, Choose_Label, Run_Menu_Row);

   type Controller_Result is record
      Status     : Controller_Status := Controller_Ignored;
      Command    : Files.Commands.Command_Id := Files.Commands.No_Command;
      Operation  : Files.Operation_Results.Operation_Result;
      Activation : Overlay_Activation := No_Activation;
      Label      : Files.Preference_Types.Color_Label := Files.Preference_Types.No_Label;
   end record;

   --  Append text to the currently focused text input.
   --
   --  @param Model Window model to update.
   --  @param Text Text to append to the focused input.
   --  @return Controller result indicating whether text changed.
   function Append_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String)
      return Controller_Result;

   --  Put text from the system clipboard into the focused text field, over
   --  what is selected in it: on one line, a line break in it a space, and
   --  no control characters. Text that is not UTF-8 is ignored, as is any
   --  with no text field focused.
   --
   --  @param Model Window model to update.
   --  @param Text The clipboard's text.
   --  @return Controller result indicating whether text changed.
   function Paste_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String)
      return Controller_Result;

   --  Execute a command through the controller's filesystem-aware routing,
   --  without the settings file: a disabled command is refused (with its
   --  reason on the error line), and a command that changes settings
   --  (Files.Commands.Requires_Settings_Path) is not applied but answered
   --  with Controller_Needs_Settings_Path, for Complete_Settings_Command.
   --
   --  @param Id Command identifier.
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Modifiers Active modifier keys.
   --  @return Controller result with any operation details.
   function Execute_Non_Settings_Command
     (Id        : Files.Commands.Command_Id;
      Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result;

   --  Finish what a controller entry without the settings path left to its
   --  caller: a Controller_Needs_Settings_Path result's settings command is
   --  applied and persisted (its enablement was checked when it was
   --  reported); any other result is returned as it is.
   --
   --  @param Reported The result an entry returned.
   --  @param Model Window model to update.
   --  @param Settings Live settings model, replaced by a settings command.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @return The applied command's result, or Reported.
   function Complete_Settings_Command
     (Reported      : Controller_Result;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result;

   --  Persist the already-applied settings model to the central settings file:
   --  for a scalar applied as the user drags or scrolls (a column width, the
   --  zoom by wheel, the window's size), which cannot make the file too big.
   --  A change that can (a list, a path) goes through Commit_Settings.
   --  A no-op when the path is empty; a write that fails, or is not durable, or
   --  is refused because the settings file could not be loaded, is reported in
   --  the window's error line while the change stays applied for the session.
   --
   --  @param Model Window whose error line reports a failed write.
   --  @param Settings Settings model to serialize; takes what another
   --    process wrote to the file since (Files.Settings.Storage.Merge_From_File).
   --  @param Settings_Path Central settings file path (empty disables persistence).
   procedure Persist_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String);

   --  Write the settings a held key stepped, once it is let go: what is in
   --  force, every accepted step, not the pane's draft again (a step the
   --  file could not hold was refused and is in force nowhere). An open
   --  pane then shows the written settings and counts them saved. The
   --  deferral is taken here (Files.Model.Take_Held_Save):
   --  with none deferred, nothing is written.
   --
   --  @param Model Window whose error line reports a failed write and whose
   --    settings pane, when open, is brought up to date.
   --  @param Settings Settings in force; takes what another process wrote.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   procedure Persist_Held_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String);

   --  Star or unstar the current folder, whatever is selected (the path
   --  bar's star), under Commit_Settings' policy. Nothing happens in a view
   --  of no folder (Recent) or while an overlay owns the input.
   --
   --  @param Model Window whose folder is starred.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Accepted True when the change took (Commit_Settings).
   procedure Toggle_Folder_Favorite
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean);

   --  Give every selected item Label (No_Label clears it) and close the
   --  label picker, under Commit_Settings' policy: an edit that would make
   --  the settings file too big to load again is refused whole.
   --
   --  @param Model Window whose selection is labelled.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Label The label to give.
   --  @param Accepted True when the change took.
   procedure Label_Selection
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Label         : Files.Preference_Types.Color_Label;
      Accepted      : out Boolean);

   --  Set the font size (zoom), under Commit_Settings' policy; the window's
   --  next frame takes it up.
   --
   --  @param Model Window that zoomed.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Size The new font pixel size (already clamped).
   --  @param Save_Now Write the file now; False puts the size in force only
   --    and defers the save as a held settings step's is (a wheel zoom, a
   --    held zoom chord): the window writes it once the wheel or keys rest,
   --    Persist_Held_Settings.
   --  @param Accepted True when the size changed and took.
   procedure Set_Font_Size
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Size          : Positive;
      Save_Now      : Boolean;
      Accepted      : out Boolean);

   --  Put View's icon zoom in force (Ctrl + wheel, Ctrl with +, - and 0).
   --  Each view keeps its own zoom.
   --
   --  @param Model The window, whose error line reports a refused change.
   --  @param Settings Live settings, replaced when the change is taken.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param View The view whose icons are zoomed.
   --  @param Zoom The icon size in percent of the view's own, already clamped.
   --  @param Save_Now Write the file now (a key press); False puts the zoom
   --    in force only and defers the save as a held settings step's is (the
   --    wheel, a held key): the window writes it once they rest,
   --    Persist_Held_Settings.
   --  @param Accepted True when the zoom changed and took.
   procedure Set_Icon_Zoom
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      View          : Files.Preference_Types.View_Mode;
      Zoom          : Files.Settings.Icon_Zoom_Percent;
      Save_Now      : Boolean;
      Accepted      : out Boolean);

   --  Put a colour theme in force for this session without writing the
   --  file (a smoke scenario shows it), through the one settings decision.
   --
   --  @param Model Window whose settings change.
   --  @param Settings Live settings model.
   --  @param Theme The theme to show.
   procedure Show_Theme
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Theme    : Files.Settings.Theme_Choice);

   --  Give a details column Width (in reference units) while it is dragged:
   --  in memory only -- Persist_Settings writes it once the drag ends -- but
   --  the window's settings moved, so other windows take them from here.
   --
   --  @param Model Window whose column is resized.
   --  @param Settings Live settings model.
   --  @param Column The column resized.
   --  @param Width Its new width in reference units.
   --  @param Changed True when the width moved.
   procedure Resize_Column
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      Width    : Natural;
      Changed  : out Boolean);

   --  Move a details column to To_Index, under Commit_Settings' policy.
   --
   --  @param Model Window whose columns are reordered.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Column The column moved.
   --  @param To_Index Where it goes.
   --  @param Accepted True when the order changed and took.
   procedure Reorder_Column
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Column        : Files.Preference_Types.Detail_Column;
      To_Index      : Files.Preference_Types.Detail_Column_Index;
      Accepted      : out Boolean);

   --  The window's own view of the persisted UI state (view mode, sort,
   --  info pane), captured before a command runs so what it changed, and only
   --  that, is written back: a value the window never adopted from another
   --  window (its view mode, its info pane) must not overwrite the shared one.
   type UI_State is record
      View      : Files.Preference_Types.View_Mode := Files.Preference_Types.Small_Icons;
      Sort      : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Ascending : Boolean := True;
      Info      : Boolean := False;
   end record;

   --  The model's UI state now.
   --  @param Model The window.
   --  @return Its view mode, sort and info-pane state.
   function UI_State_Of (Model : Files.Model.Window_Model) return UI_State;

   --  Write the UI state a command changed in the model (against Before, the
   --  model's state before it ran) into the settings and persist it.
   --  @param Model Window model the command ran on.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Before The model's UI state before the command ran.
   --  @param Accepted True when a change was written and took.
   procedure Persist_UI_State
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Before        : UI_State;
      Accepted      : out Boolean);

   --  Show a slideshow's next picture when the one shown has had its time
   --  (Files.Model.Quick_Look.Slide_Is_Due).
   --
   --  @param Model Window whose preview it is.
   --  @param Now The time now.
   procedure Advance_Slideshow (Model : in out Files.Model.Window_Model; Now : Ada.Real_Time.Time);

   --  Go on to the folder's next song and play it, once the previewed one has
   --  ended and is to be followed (Files.Model.Playback.Plays_On).
   --
   --  @param Model Window whose preview it is.
   procedure Advance_Songs (Model : in out Files.Model.Window_Model);

   --  Advance the window's foreground job (a long paste, a helper) by up to
   --  Steps actions, then carry the stored favorites, labels and recent
   --  paths along the moves it queued (Follow_Path_Moves): a finished
   --  background move carries its labels along. Nothing while no job runs.
   --
   --  @param Model Window whose job advances.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Steps At most this many of the job's actions.
   procedure Advance_Foreground_Job
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Steps         : Positive);

   --  Release the window's jobs as it closes: its folder-size measurement
   --  is stopped, a foreground job is asked to stop as the user's Cancel
   --  asks (a helper keeps its grace to put back an original it was
   --  replacing), what a paste did so far reaches the history, and a
   --  background read is cancelled. Releasing them again does nothing more.
   --
   --  @param Model Window whose jobs end.
   procedure Release_Jobs (Model : in out Files.Model.Window_Model);

   --  End a window, the one way a window closes: an operation helper still
   --  running asked to stop and polled to its end for a bounded time, so
   --  what it moved so far is known; its jobs released (Release_Jobs), then
   --  its history (Files.Operations.History.Release_History) -- in that
   --  order, so the originals a paste replaced so far are in the history
   --  that sends them to the system trash -- then its settings written
   --  once: what a held key, wheel or zoom chord deferred
   --  (Files.Model.Take_Held_Save) with the window's size kept for the next
   --  window and the path moves its jobs made (labels, favorites and recent
   --  paths follow them; a file too full for them forgets the paths they
   --  left), under Commit_Settings' policy. The window has ended: what the
   --  write takes in from another process is put in force but not followed
   --  -- no read starts, no tree is seeded. A column drag the close cut
   --  short (Dragged) is written in that same write, as a held save is: its
   --  moves put the width in force, and only the drag's end would have
   --  written it. Nothing is written when no save is deferred, no drag is
   --  cut short and the size is the stored one (or unknown).
   --
   --  @param Model Window that ends.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Width Window width in screen units; 0 when unknown.
   --  @param Height Window height in screen units; 0 when unknown.
   --  @param Dragged True when a column drag still under way changed a width.
   procedure End_Window
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Width         : Natural;
      Height        : Natural;
      Dragged       : Boolean := False);

   --  A press on one of the search bar's controls, or Enter on it: a menu
   --  opens, the pattern switch turns, and the last one clears the filter and
   --  every choice (Clear_Filter_Command). Ignored under an overlay.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Which The control.
   --  @return Controller result with the executed operation, when any.
   function Handle_Search_Control
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Which    : Files.Search_Bar.Control)
      return Controller_Result;

   --  An option of the search bar's open menu chosen: the menu closes, the
   --  shown folder's items follow, and where the bar searches further than
   --  them, the search runs at once.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Option The option, 1 the menu's first; one it does not have is
   --    ignored, as is any while no menu is open.
   --  @return Controller result with the executed operation, when any.
   function Handle_Search_Option
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Option   : Positive)
      return Controller_Result;

   --  Toggle one permission bit of the selection from the info pane, while it
   --  is open and no overlay owns the input.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by the operation.
   --  @param Bit Permission bit, 0 (others execute) .. 8 (owner read).
   --  @return Controller result with the operation's outcome.
   function Handle_Permission_Toggle
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Bit      : Natural)
      return Controller_Result;

   --  Open the info pane's owner or group editor, prefilled with the id.
   --
   --  @param Model Window model to update.
   --  @param Group True for the group, False for the owner.
   --  @return Controller result.
   function Handle_Ownership_Edit
     (Model : in out Files.Model.Window_Model;
      Group : Boolean)
      return Controller_Result;

   --  Take settings another window changed (Shared) as this window's own,
   --  put in force as Take_In_Settings does: an open settings pane is
   --  refreshed (Files.Overlays.Settings_Form.Refresh_Draft), so its next save
   --  cannot write the old values back; the listing is reloaded when what it
   --  lists or how it names entries' types changed; an open command palette
   --  lists its commands again (a shortcut the other window rebound).
   --
   --  A Closing window (about to end, End_Window) only takes them, so its
   --  own last write cannot put the old ones back: it follows nothing --
   --  no read starts, no tree is seeded, no overlay is refreshed.
   --
   --  @param Model This window's model.
   --  @param Settings This window's live settings, replaced by Shared.
   --  @param Shared The settings another window committed.
   --  @param Closing The window is about to end.
   procedure Adopt_Shared_Settings
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Shared   : Files.Settings.Settings_Model;
      Closing  : Boolean := False);

   --  What every key and action dispatch ends with: any item opened folded
   --  into the recent list with the queued path moves (Note_Recent_Opens),
   --  and the selected item's lazily computed extra info
   --  (Files.Refresh.Ensure_Selected_Item_Extra).
   --
   --  @param Model Model whose queues are drained.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Accepted True when a settings change took.
   procedure Finish_Dispatch
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean);

   --  Open the search saved under Name, as choosing it in the drive selector
   --  does: for a window started on one. That there is none of the name, or
   --  that its folder cannot be opened, is said in the window.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Name The saved search's name.
   procedure Start_Saved_Search
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Name          : String);

   --  Answer a button of the open paste-conflict dialog: Replace, Skip,
   --  Rename or Cancel answer it, Apply All flips whether the answer applies
   --  to the rest.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by the paste.
   --  @param Button The button clicked.
   --  @return Controller result with the paste's outcome; ignored with no
   --    conflict open or no button.
   function Handle_Conflict_Button
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Button   : Files.Input_Actions.Conflict_Button_Kind)
      return Controller_Result;

   --  A click on a control of the print dialog.
   --
   --  @param Model Window model to update.
   --  @param Button The control clicked.
   --  @return Controller result; ignored with no dialog open or no control.
   function Handle_Print_Button
     (Model  : in out Files.Model.Window_Model;
      Button : Files.Print_Types.Print_Button_Kind)
      return Controller_Result;

   --  Have the running foreground job wait, or go on.
   --
   --  @param Model Window model to update.
   --  @return Controller result; ignored with no job.
   function Toggle_Foreground_Job_Pause (Model : in out Files.Model.Window_Model) return Controller_Result;

   --  Cancel the running foreground job (a paste or an operation,
   --  Files.Job_Drivers.Foreground) and finish over what is done (copies kept).
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by the job.
   --  @return Controller result with the job's outcome.
   function Handle_Foreground_Job_Cancel
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result;

   --  Select a root-selector row by index.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Root_Index One-based root selector index, or zero for no row.
   --  @return Controller result with navigation details.
   function Handle_Root_Click
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Natural)
      return Controller_Result;

   --  Navigate to a breadcrumb segment's ancestor directory.
   --
   --  The segment index refers to the segmentation of the current path produced
   --  by Files.Breadcrumbs; the matching ancestor directory is loaded and made
   --  current. A zero or out-of-range index, or the non-navigable elision
   --  marker, is ignored.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory classification.
   --  @param Segment_Index One-based breadcrumb segment index, or zero.
   --  @return Controller result with navigation details.
   function Handle_Breadcrumb_Click
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Segment_Index : Natural)
      return Controller_Result;

   --  Confirm the modal Copy to.../Move to... destination picker: copy or
   --  move the captured sources into the highlighted directory, and end the
   --  pick once that has started. Enter and the picker's Choose button both
   --  come here. A pick with no target yet (a newly seeded tree with no
   --  visible rows) or a paste that does not start (its error on the error
   --  line) leaves the picker open for another choice.
   --
   --  @param Model Window model whose pick is confirmed.
   --  @param Settings Settings model the paste reads.
   --  @return Executed (Copy_To_Command or Move_To_Command, with the paste's
   --    result) when the copy or move started; Ignored, with the paste's
   --    result when there was one, otherwise.
   function Confirm_Tree_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result;

   --  Expand or collapse a folder-tree node, loading its children on first
   --  expand. It reports no command: the tree's own open/close command is
   --  Toggle_Folder_Tree_Command. A zero or out-of-range index is ignored.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory classification.
   --  @param Node_Index One-based tree node index, or zero.
   --  @return Controller result describing the tree change.
   function Toggle_Tree_Node
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Node_Index : Natural)
      return Controller_Result;

   --  Activate a folder-tree node: in a Copy to/Move to pick it becomes the
   --  destination; otherwise its folder is opened and the node expanded. A
   --  zero or out-of-range index is ignored.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used for directory classification.
   --  @param Node_Index One-based tree node index, or zero.
   --  @return Controller result describing the pick or the navigation.
   function Activate_Tree_Node
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Node_Index : Natural)
      return Controller_Result;

   --  A click on the command palette: the row under (X, Y) selected and
   --  activated as Enter activates it (Activate_Palette_Command); ignored
   --  when the palette is closed or the click hits no row.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param X Click column, in window pixels.
   --  @param Y Click row, in window pixels.
   --  @param Modifiers Active modifier keys for open actions.
   --  @return Controller result; Controller_Ignored when nothing ran.
   function Click_Palette_Row
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      X         : Integer;
      Y         : Integer;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result;

   --  A right-click: the context menu for what it hit opened at (X, Y) --
   --  the details header's column menu, an item's (selecting the item
   --  first when it was not selected, so the menu's commands act on what
   --  the user sees), or the empty view's -- or the open menu closed.
   --  Swallowed behind an overlay that owns the input, as a left-click is;
   --  a click on the open menu itself is left to it.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Target What the click hit.
   --  @param Item_Index One-based visible item index, or zero for none.
   --  @param X Click column, in window pixels.
   --  @param Y Click row, in window pixels.
   --  @return Controller result of the item selection, if any.
   function Handle_Right_Click
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Target     : Files.Input_Actions.Right_Click_Target;
      Item_Index : Natural;
      X          : Natural;
      Y          : Natural)
      return Controller_Result;

   --  The context menu closed for a row of it that was chosen (the caller
   --  then runs the row's command).
   --
   --  @param Model Window model to update.
   procedure Close_Context_Menu (Model : in out Files.Model.Window_Model);

   --  A marquee drag's selection: exactly the visible rows Rows (one-based,
   --  repeats ignored).
   --
   --  @param Model Window model to update.
   --  @param Rows The rows the marquee selects.
   procedure Select_Marquee_Rows
     (Model : in out Files.Model.Window_Model;
      Rows  : Files.Model.Selection.Visible_Index_List);

   --  Open the folder at Visible_Index in place in the Details list, or
   --  close it when it is open: a click on its arrow
   --  (Files.Model.Expansion). Nothing for a file, or where folders do not
   --  open in place.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model for the listing.
   --  @param Visible_Index One-based visible item index.
   --  @return Command executed when the folder opened or closed, else ignored.
   function Toggle_Folder_In_Place
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Visible_Index : Natural)
      return Controller_Result;

   --  Select or activate a visible item.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Visible_Index One-based visible item index, or zero for no item.
   --  @param Activate True to open the item after selecting it.
   --  @param Modifiers Active modifier keys for open actions.
   --  @return Controller result with selection or open details.
   function Handle_Item_Click
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Visible_Index : Natural;
      Activate      : Boolean := False;
      Modifiers     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result;

   --  Drop the selection, dragged within the window, on a visible item: a
   --  folder there receives it through the paste engine (its conflict dialog
   --  and progress overlay), copied with Ctrl and moved otherwise. A drop on
   --  a file, on no item, or with nothing selected does nothing.
   --
   --  @param Model Window model whose selection is dropped.
   --  @param Settings Settings model the paste reads.
   --  @param Target_Index One-based visible index of the item dropped on, or zero.
   --  @param Modifiers Modifier keys held at the release (Ctrl copies).
   --  @param Destination With no item: the folder dropped into (another
   --    tab's, its tab dropped on), "" for none.
   --  @return Executed (Copy_To_Command or Move_To_Command, with the paste's
   --    result) when the paste started; Ignored, with the paste's result when
   --    there was one, otherwise.
   function Handle_Item_Drop
     (Model        : in out Files.Model.Window_Model;
      Settings     : Files.Settings.Settings_Model;
      Target_Index : Natural;
      Modifiers    : Guikit.Input.Modifier_Set;
      Destination  : String := "")
      return Controller_Result;

   --  Import the drop Source holds (Handle_Drop_Import), once the window
   --  accepts one (Accepts_Drop_Import): while an overlay owns the input the
   --  drop stays queued in Source, to be imported when the overlay closes.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Source The window's queue of dropped paths.
   procedure Import_Pending_Drops
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Source   : in out Files.Drop_Events.Drop_Event_Source);

   --  Handle a scroll action for a specific scrollable area.
   --
   --  @param Model Window model to update.
   --  @param Target Scrollable area that should consume the movement.
   --  @param Lines Positive values scroll down; negative values scroll up.
   --  @return Controller result describing whether visible state changed.
   function Handle_Targeted_Scroll
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Lines  : Integer)
      return Controller_Result;

   --  Place Target at Position -- lines, or rows for the tree panel -- as
   --  a scrollbar drag or a marquee's auto-scroll does: they place a region
   --  where the pointer is, where Handle_Targeted_Scroll moves it by steps.
   --  An overlay that keeps its own scrollbar (the settings pane, the regexp
   --  helper, the palette) is left as it is: Drag_Overlay_Scrollbar moves it.
   --
   --  @param Model Window model to update.
   --  @param Target Scrollable area to place.
   --  @param Position Its new position, clamped by the region.
   procedure Scroll_To
     (Model    : in out Files.Model.Window_Model;
      Target   : Files.Input_Actions.Scroll_Target;
      Position : Natural);

   --  Offer a press to the scrollbar of the overlay on top, where the
   --  overlay keeps its own: the settings pane, the regexp helper and the
   --  command palette, an open list in the first two included. On the thumb
   --  it takes hold of it, beside it it turns a page.
   --
   --  @param Model Window model to update.
   --  @param X Pointer X in frame pixels.
   --  @param Y Pointer Y in frame pixels.
   --  @return Its region, or No_Scroll_Target when the press was not on one.
   function Press_Overlay_Scrollbar
     (Model : in out Files.Model.Window_Model;
      X     : Integer;
      Y     : Integer)
      return Files.Input_Actions.Scroll_Target;

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param Model Window model to update.
   --  @param Target The region Press_Overlay_Scrollbar answered.
   --  @param Y Pointer Y in frame pixels.
   procedure Drag_Overlay_Scrollbar
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Y      : Integer);

   --  Bring the selection into view (the window's Reveal_Selection, which
   --  measured where it is): the main view scrolls to Lines when that is
   --  not where it is, and the pending reveal is settled either way.
   --
   --  @param Model Window model to update.
   --  @param Lines The main view's scroll that shows the selection, or
   --    Current when the window could not place it (no selection, no
   --    window) and only the pending reveal is settled.
   --  @param Current False when Lines is no measured position.
   procedure Reveal_Selection
     (Model   : in out Files.Model.Window_Model;
      Lines   : Natural;
      Current : Boolean := True);

   --  Band and order the items by the grouping Settings hold
   --  (Files.Model.Sync_Grouping) before the window reads or walks them --
   --  before each of its steps, a snapshot built and a key dispatched: a
   --  step that navigated or reloaded replaced the items, and what follows
   --  in the same pass walks them in the drawn group order.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings, whose grouping is followed.
   procedure Sync_Grouping
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model);

   --  Note whether the key being dispatched is a held key's repeat (the
   --  settings pane and the zoom then put a change in force and save it
   --  once the key rests); Files.Interaction.Handle_Key notes it around
   --  each key.
   --
   --  @param Model Window model to update.
   --  @param Repeated True while a repeat is dispatched.
   procedure Note_Key_Repeat
     (Model    : in out Files.Model.Window_Model;
      Repeated : Boolean);

   --  Note how the main view is laid out, as the window measured it before
   --  a key is fired: the grid's columns (the arrow keys' row width) and
   --  the rows a page holds (Page Up and Page Down).
   --
   --  @param Model Window model to update.
   --  @param Columns Items per grid row.
   --  @param Page_Rows Rows the main view shows at once.
   procedure Set_Grid_Metrics
     (Model     : in out Files.Model.Window_Model;
      Columns   : Positive;
      Page_Rows : Positive);

   --  Note that the window system took the window out of full screen
   --  (a shortcut of its own): the model no longer wants it.
   --
   --  @param Model Model to update.
   procedure Note_Full_Screen_Left (Model : in out Files.Model.Window_Model);

   --  Full screen is the window's: another tab's or pane's model shown in
   --  it takes over whether it is wanted, and the one put away wants it no
   --  longer.
   --
   --  @param From The model shown until now.
   --  @param To The model shown in its place.
   procedure Carry_Full_Screen (From, To : in out Files.Model.Window_Model);

   --  Ask the window layer for a tab: shown, or closed on its close button
   --  (a press on the tab bar).
   --
   --  @param Model Model to update.
   --  @param Tab Which tab, counted from 1.
   --  @param Close True to close it.
   procedure Ask_For_Tab (Model : in out Files.Model.Window_Model; Tab : Positive; Close : Boolean);

   --  Tell a model whether its window shows two panes, and the folder the
   --  other pane shows (Files.Model.Tabs.Set_Other_Pane).
   --
   --  @param Model Model to update.
   --  @param Split Whether the window is split.
   --  @param Other The other pane's folder; "" when not split.
   procedure Note_Other_Pane (Model : in out Files.Model.Window_Model; Split : Boolean; Other : String);

   --  Re-read a pane's folder when it changed on disk
   --  (Files.Operations.Refresh_If_Changed): for the pane of a split window
   --  that is not the active one, which the window's watch does not follow.
   --
   --  @param Model Model to update.
   --  @param Settings Settings in effect.
   procedure Reread_If_Changed (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model);

   --  Ask the window layer to move a tab (a tab dragged along the bar).
   --
   --  @param Model Model to update.
   --  @param From The tab moved, counted from 1.
   --  @param To Where it goes.
   procedure Ask_For_Tab_Move (Model : in out Files.Model.Window_Model; From : Positive; To : Positive);

   --  Ask the window layer to move a tab into a window of its own (a tab
   --  dragged off the bar).
   --
   --  @param Model Model to update.
   --  @param Tab The tab, counted from 1.
   procedure Ask_For_Tab_Window (Model : in out Files.Model.Window_Model; Tab : Positive);

   --  Ask the window layer to show a tab and open its right-click menu (a
   --  right press on the tab bar). A menu open now closes.
   --
   --  @param Model Model to update.
   --  @param Tab The tab, counted from 1.
   --  @param X Where the menu opens, in frame pixels.
   --  @param Y Where the menu opens, in frame pixels.
   procedure Ask_For_Tab_Menu (Model : in out Files.Model.Window_Model; Tab : Positive; X, Y : Natural);

   --  Tell the model where the shown tab, being dragged, would go if let go
   --  now (Files.Model.Tabs.Set_Drag), for the tab bar to mark.
   --
   --  @param Model Model to update.
   --  @param Target The place it would move to, counted from 1; 0 for none.
   --  @param Window True when it would go into a window of its own.
   --  @param Joins True when it is another window's tab, coming in at Target.
   procedure Show_Tab_Drag
     (Model : in out Files.Model.Window_Model; Target : Natural; Window : Boolean; Joins : Boolean := False);

   --  Give a closed tab opened again the rest of what was kept of it.
   --
   --  @param Model The model just opened on its folder.
   --  @param Kept What was kept (Files.Model.Tabs.Keep).
   procedure Bring_Back_Tab (Model : in out Files.Model.Window_Model; Kept : Files.Model.Tabs.Kept_Tab);

   --  Open the tab's right-click menu, unless another overlay owns the input.
   --
   --  @param Model The shown tab's model.
   --  @param X Where the menu opens, in frame pixels.
   --  @param Y Where the menu opens, in frame pixels.
   procedure Open_Tab_Menu (Model : in out Files.Model.Window_Model; X, Y : Natural);

   --  Take what a command asked of the window layer (Files.Model.Tabs).
   --
   --  @param Model Model to update.
   --  @return The request, once; No_Request until the next.
   function Take_Tab_Request (Model : in out Files.Model.Window_Model) return Files.Model.Tabs.Request;

   --  Tell the model the tabs its window shows, for the tab bar.
   --
   --  @param Model Model to update.
   --  @param Paths Each tab's folder, in order.
   --  @param Active Which of them is this model's.
   --  @param First The first one the bar shows, when it is scrolled.
   --  @param Can_Reopen Whether the window has a closed tab to open again.
   procedure Show_Tabs
     (Model  : in out Files.Model.Window_Model;
      Paths  : Files.Types.String_Vectors.Vector;
      Active : Positive;
      First  : Positive;
      Can_Reopen : Boolean);

   --  Tell an open image preview the box a full-size image is shown in:
   --  its content box less the scroll bars' room.
   --
   --  @param Model Model to update.
   --  @param Width The box's width in pixels.
   --  @param Height Its height.
   procedure Set_Preview_Box (Model : in out Files.Model.Window_Model; Width : Natural; Height : Natural);

   --  Note how an open text preview is laid out, as the window measured it
   --  before a key is fired: how far its text scrolls and the rows a page
   --  of it holds (Page Up, Page Down, Home and End page through it).
   --
   --  @param Model Window model to update.
   --  @param Max_Scroll The greatest scroll offset in rows; 0 when all fits.
   --  @param Page_Rows Rows of text the panel shows.
   procedure Set_Quick_Look_Metrics
     (Model      : in out Files.Model.Window_Model;
      Max_Scroll : Natural;
      Page_Rows  : Natural);

   --  Select a preview's text with the pointer.
   --
   --  @param Model Window model to update.
   --  @param Spot Where the pointer is.
   --  @param Unit What a press selects by; what it was begun by when extended.
   --  @param Extend Whether what is selected goes on to there, rather than
   --    begin there.
   --  @return What came of it.
   function Handle_Preview_Text
     (Model  : in out Files.Model.Window_Model;
      Spot   : Files.Quick_Look.Text_Spot;
      Unit   : Files.Quick_Look.Selection_Unit;
      Extend : Boolean)
      return Controller_Result;

   --  Scroll an open text preview to the match its search shows, as the
   --  window laid the text out (Files.Model.Quick_Look.Reveal_Match).
   --
   --  @param Model Window model to update.
   --  @param Row The text row the match begins on; 0 when it has none.
   --  @param Page_Rows Rows of text the panel shows.
   --  @param Max_Scroll The greatest scroll offset in rows.
   procedure Reveal_Preview_Match
     (Model      : in out Files.Model.Window_Model;
      Row        : Natural;
      Page_Rows  : Natural;
      Max_Scroll : Natural);

   --  End a grid type-ahead prefix the user paused after (the window's
   --  timeout), so a keystroke after it starts afresh.
   --
   --  @param Model Window model to update.
   procedure Expire_Type_Ahead (Model : in out Files.Model.Window_Model);

   --  Drop the bottom bar's "Opening ..." once its time is over
   --  (Files.Model.Note_Launch).
   --
   --  @param Model Window model whose launch notice to end.
   procedure Expire_Launch_Notice (Model : in out Files.Model.Window_Model);

   --  Note that the text a copy asked to put on the system clipboard is
   --  there now (the window wrote it).
   --
   --  @param Model Window model to update.
   procedure Note_System_Clipboard_Written (Model : in out Files.Model.Window_Model);

   --  Open the folder a server was reached at (Connect to Server) as the
   --  window's view, and have the known servers read again.
   --
   --  @param Model Window model with a reached server.
   --  @param Settings Settings model used to classify what is listed.
   procedure Open_Reached_Server
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model);

   --  Install the servers Connect to Server reached before.
   --
   --  @param Model Window model to update.
   --  @param Servers Freshest first.
   procedure Show_Known_Servers
     (Model   : in out Files.Model.Window_Model;
      Servers : Files.Types.String_Vectors.Vector);

   --  Set a window the event loop runs up to work as the GUI does: its
   --  transfers, operations and reads run in the background, and its
   --  tree's children are read by the worker (an expand only asks).
   --
   --  @param Model Window model to set up.
   procedure Open_Window (Model : in out Files.Model.Window_Model);

   --  Hand the settings a browser window opened in its pane to the
   --  settings' own window: the pane closes here.
   --
   --  @param Model The browser window's model.
   procedure Yield_Settings_Pane (Model : in out Files.Model.Window_Model);

   --  Set up the model of the settings' own window: no listing, the
   --  settings pane open over all of it on a draft of Settings.
   --
   --  @param Model Model to set up, not yet initialized.
   --  @param Settings The settings the pane opens on.
   --  @param Path The folder of the window that asked, the model's place.
   procedure Open_Settings_Window
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Path     : String);

   --  Hand the preview a browser window opened to a preview's own window:
   --  that window takes the browser's listing with the previewed item
   --  selected, and the preview closes in the browser.
   --
   --  @param Source The browser window's model, its preview open.
   --  @param Target The preview window's model: new, or one showing an
   --    earlier preview, whose work is let go first.
   --  @param Settings The settings in force, for the listing's order.
   procedure Open_Preview_Window
     (Source   : in out Files.Model.Window_Model;
      Target   : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model);

   --  Open the preview of an extracted text (Files.Extracting), whole
   --  however long it is, to be handed to a window of its own
   --  (Open_Preview_Window).
   --
   --  @param Model A model showing the text's folder.
   procedure Preview_Extracted_Text (Model : in out Files.Model.Window_Model);

   --  Take the work an Extract Text command began, for the window layer to
   --  show in a window of its own, and discard as that closes.
   --
   --  @param Model The model of the window the command ran in.
   --  @return The work's folder (Files.Extracting), once; else "".
   function Take_Extracted_Text (Model : in out Files.Model.Window_Model) return String;

   --  Zoom the open preview: what the zoom chords and Ctrl with the wheel
   --  do while one is open.
   --
   --  @param Model Window model, its preview open.
   --  @param Steps Steps in (positive) or out; Integer'First resets.
   --  @param Held Keep what is at At_X, At_Y (the pointer) where it is, not
   --    the middle.
   --  @param At_X A place in the preview's content box, from its left edge.
   --  @param At_Y From its top edge.
   procedure Zoom_Preview
     (Model : in out Files.Model.Window_Model;
      Steps : Integer;
      Held  : Boolean := False;
      At_X  : Integer := 0;
      At_Y  : Integer := 0);

   --  Zoom the open preview to a percentage: what a press or drag along the
   --  slider of its bottom bar does. An image snaps to full size close to it.
   --
   --  @param Model Window model, its preview open.
   --  @param Percent The zoom, held to the preview's limits.
   --  @param Snap False zooms to just what is asked (a screen reader's value).
   procedure Set_Preview_Zoom
     (Model   : in out Files.Model.Window_Model;
      Percent : Positive;
      Snap    : Boolean := True);

   --  Move the sound of the preview shown to another place: what a press or
   --  drag along its sound bar does.
   --
   --  @param Model Window model, its preview open.
   --  @param Position The place, in milliseconds.
   --  @param Settled False while the slider is held: the place is shown, and
   --    played from once it is let go.
   procedure Set_Preview_Position
     (Model : in out Files.Model.Window_Model; Position : Natural; Settled : Boolean);

   --  Set how loud the preview's sound is played.
   --
   --  @param Model Window model, its preview open.
   --  @param Volume In percent.
   procedure Set_Preview_Volume
     (Model : in out Files.Model.Window_Model; Volume : Files.Sound_Types.Volume_Percent);

   --  Move the part shown of a previewed image zoomed past its fit.
   --
   --  @param Model Window model, its preview open.
   --  @param Right Steps to the right (negative: left).
   --  @param Down Steps down (negative: up).
   procedure Pan_Preview (Model : in out Files.Model.Window_Model; Right : Integer; Down : Integer);

   --  Close a preview's own window's preview: what its close button and
   --  the last browser window's closing ask.
   --
   --  @param Model The preview window's model.
   --  @return True when the window is to close; False when a folder was
   --    opened from it, which makes it a browser window showing that folder.
   function End_Preview_Window (Model : in out Files.Model.Window_Model) return Boolean;

   --  Say that a job's transport could not be recovered safely
   --  (Files.Jobs.Scavenger.Has_Unrecoverable): the window's error line.
   --
   --  @param Model Window model to update.
   procedure Report_Unsafe_Transport (Model : in out Files.Model.Window_Model);

   --  Take out of the favorites every one whose target is gone for good
   --  (Files.Operations.Tree.Favorite_Is_Gone), write the settings, and list
   --  an open root selector again without them. Nothing happens when every
   --  favorite is still there, or cannot be told to be gone.
   --
   --  @param Model Window model whose root selector may be open.
   --  @param Settings Live settings holding the favorites.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   procedure Forget_Gone_Favorites
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String);

   --  Focus a text field from a mouse click and place its cursor.
   --
   --  @param Model Window model to update.
   --  @param Target Text input target to focus.
   --  @param Cursor_Position Zero-based cursor position to set after focus.
   --  @param Item_Index Visible row index of a clicked rename field (0 otherwise).
   --  @param Extend Whether the field's text from where its selection began to
   --    Cursor_Position is selected (the pointer dragged over it, or a click
   --    with Shift); a click that first focuses the field selects nothing.
   --  @param Word Whether the field's word at Cursor_Position is selected
   --    (a double click).
   --  @return Controller result describing whether text focus changed.
   function Handle_Text_Click
     (Model           : in out Files.Model.Window_Model;
      Target          : Files.UI_Types.Focus_Target;
      Cursor_Position : Natural;
      Item_Index      : Natural := 0;
      Extend          : Boolean := False;
      Word            : Boolean := False)
      return Controller_Result;

   --  Handle a click inside the settings pane at a window coordinate: the panel
   --  hit-tests it (focusing/toggling/choosing/stepping/pressing), then the
   --  emitted change is applied to the draft.
   --
   --  @param Model Window model to update.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return Controller result describing whether settings state changed.
   function Handle_Settings_Click
     (Model : in out Files.Model.Window_Model;
      X     : Integer;
      Y     : Integer)
      return Controller_Result;

   --  Handle a press in the regexp helper: its form resolves it, and what it
   --  changed is followed; its buttons close it, one taking the expression
   --  over into the filter.
   --
   --  @param Model Window model to update.
   --  @param Settings The settings in force.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return Controller result describing what the press did.
   function Handle_Regexp_Click
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      X        : Integer;
      Y        : Integer)
      return Controller_Result;

   --  Handle one key press using focus-aware command routing. The overlay on
   --  top (Files.Model.Topmost_Overlay) alone owns the keyboard, and Escape
   --  closes it. A settings command the key resolves to is answered with
   --  Controller_Needs_Settings_Path, and Enter on the label picker or the
   --  context menu with Controller_Activation_Requested.
   --
   --  The key arrives translated (Files.Interaction.Handle_Key asks
   --  Files.Events.Translate_Key, as the window layer translates pointer
   --  input), and raw, which text editing and the overlays read.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Key Key code.
   --  @param Action The input action Key and Modifiers translate to.
   --  @param Modifiers Active modifier keys.
   --  @param Tree_Page_Rows Folder-tree rows visible in the live viewport, or
   --    zero when geometry is unavailable.
   --  @return Controller result with any operation details.
   function Handle_Key
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Key       : Guikit.Input.Key_Code;
      Action    : Files.Input_Actions.Input_Action;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Tree_Page_Rows : Natural := 0)
      return Controller_Result;

private

   --  Right or Left in the Details list where folders open in place, as in
   --  a tree: Right opens the selected folder, or moves into an open one;
   --  Left closes it, or moves to the folder an item is in.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model for the listing.
   --  @param Right Right was pressed, else Left.
   --  @return What changed; ignored when nothing could.
   function Step_In_Tree
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Right    : Boolean)
      return Controller_Result;

   --  Stop the window's folder-size measurement and discard what it had not
   --  yet published (part of Release_Jobs).
   --
   --  @param Model Window whose measurements to cancel.
   procedure Cancel_Folder_Scan (Model : in out Files.Model.Window_Model);

   --  Carry the stored favorites, labels and recent paths along the moves,
   --  renames and removals the model queued (Files.Model.Recent), under
   --  Commit_Settings' policy: longer paths that would make the file too big
   --  to load again leave the references where they were, said in the error
   --  line. A background job's finish calls this; an input's dispatch calls
   --  Note_Recent_Opens, which takes both queues.
   --
   --  @param Model Model whose queued moves are drained.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @return True when a stored path changed and the change took.
   function Follow_Path_Moves
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Boolean;

   --  Act on the command palette's highlighted command (from Command_Palette.Selected_Id),
   --  the one activation a click on a row and Enter share: launch the chosen
   --  application in Open-With mode, otherwise execute the command
   --  (Execute_Non_Settings_Command, so a settings command comes back for
   --  Complete_Settings_Command). Application preflight and spawn failures
   --  are returned as failed operations; handled selections close the palette.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Modifiers Active modifier keys for open actions.
   --  @return Controller result with command or operation details.
   function Activate_Palette_Command
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result;

   --  Fold the paths the model queued while opening items into the recent
   --  list, with the queued path moves, as one settings edit and one write.
   --  A no-op when both queues are empty, so it is safe after every dispatch.
   --  Should the recent list make the file too big, the moves alone go in.
   --
   --  @param Model Model whose queues are drained.
   --  @param Settings Live settings model.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Accepted True when a change took.
   procedure Note_Recent_Opens
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean);

   --  The one policy for a settings change, wherever it comes from: Updated
   --  replaces Settings and is saved -- a write that fails or is not durable
   --  is reported in the window's error line and the result, never by
   --  dropping the change -- unless the file could not hold it (it would not
   --  load again): then the change is refused whole, Settings stays as it
   --  was, and the error line says the settings are full. (Settings that
   --  already would not load take the change in memory, unsaved.) An
   --  Updated equal to Settings writes nothing.
   --
   --  @param Model Window whose error line reports a refused change or a failed write.
   --  @param Settings Live settings model, replaced by Updated when it is accepted.
   --  @param Updated The settings with the change made.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @return The write's result; Success is False for a refused change.
   function Commit_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String)
      return Files.Settings.Settings_Write_Result;

   --  Commit_Settings, saying whether the change took.
   --
   --  @param Model Window whose error line reports a refused change or a failed write.
   --  @param Settings Live settings model, replaced by Updated when it is accepted.
   --  @param Updated The settings with the change made.
   --  @param Settings_Path Central settings file path (empty disables persistence).
   --  @param Accepted True when Updated differed from Settings and is now the
   --    live settings (written, or with the write's failure on the error line);
   --    False when it changed nothing or was refused.
   procedure Commit_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean);

   --  Whether dropped paths may be imported now: not while an overlay owns
   --  the input (a dialog, the palette, a paste's progress), which would turn
   --  the import away. Until it closes the drop stays queued, not lost.
   --
   --  @param Model Window model to inspect.
   --  @return True when Handle_Drop_Import would import a drop.
   function Accepts_Drop_Import (Model : Files.Model.Window_Model) return Boolean;

   --  Import paths dropped into the current window through the paste engine, so
   --  a drop gets the same conflict dialog and resumable progress/cancel overlay
   --  as clipboard paste (a name collision arms the dialog instead of silently
   --  auto-renaming).
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by operations.
   --  @param Source_Paths Dropped filesystem paths.
   --  @param Mode Copy or move mode.
   --  @return Controller result with drop-import operation details.
   function Handle_Drop_Import
     (Model        : in out Files.Model.Window_Model;
      Settings     : Files.Settings.Settings_Model;
      Source_Paths : Files.Types.String_Vectors.Vector;
      Mode         : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy)
      return Controller_Result;

   --  Validate, apply, refresh, and save edited settings (Commit_Settings): a
   --  valid draft is applied even when the save then fails, and the failure
   --  is reported; one the file could not hold is refused. An unchanged draft
   --  is written again, so Save retries a save that failed.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings model, replaced when the draft is valid.
   --  @param Settings_Path Central settings file path.
   --  @return Controller result with persistence operation details.
   function Save_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result;

   --  Replace the text of the currently focused text input.
   --
   --  @param Model Window model to update.
   --  @param Text New text for the focused input.
   procedure Replace_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String);

   --  Toggle hidden-file visibility, persist it, and reload the directory.
   --
   --  Flips Settings.Show_Hidden_Files, refreshes the current directory so it
   --  reloads with the new visibility, and writes the settings file. Like every
   --  settings change, a save failure keeps the change for the session: the
   --  model error is set and the result's operation reports the failure.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings model whose visibility flag is flipped.
   --  @param Settings_Path Central settings file path.
   --  @return Controller result with persistence operation details.
   function Toggle_Hidden_Files
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result;

   --  Cycle the status bar's disk-space field through free space, used space,
   --  a bar and the listed items' total (Show_Used_Space, Show_Space_Bar,
   --  Show_Item_Totals) and persist it. Display only: the item list is
   --  unchanged and the directory is not reloaded.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings model whose space-display flags change.
   --  @param Settings_Path Central settings file path.
   --  @return Controller result with persistence operation details.
   function Toggle_Free_Space_Display
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result;

end Files.Controller;
