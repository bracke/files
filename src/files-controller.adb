with Files.Folder_Differences;
with Files.Command_Reasons;
with Files.Filter_Terms;
with Hostkit.Desktop_Background;
with Hostkit.Elevation;
with Hostkit.Sharing;
with Files.Model.Creation;
with Files.Model.Handover;
with Files.Model.Network;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.Model.Quick_Look;
with Files.Model.Field_Selection;
with Files.Model.Folder_Sizes;
with Files.Folder_Size.Measuring;
with Files.Diagnostics;
with Files.Model.Clipboard;
with Files.Model.Jobs;
with Files.Commands.Keymap_Settings;
with Files.Operations.Navigation;
with Files.Operations.Opening;
with Files.Operations.Metadata;
with Files.Operations.Tree;
with Files.Settings.Drafts;
with Files.Model.Ownership_Input;
with Files.Model.Info_Pane;
with Files.Label_Names;
with Files.Model.Search_Bar;
with Files.Model.Filtering;
with Files.File_System.Search;
with Files.Overlays.Settings_Form;
with Files.IO.Fs_Primitives;
with Files.Job_Drivers.Foreground;
with Files.Timing;
with Files.Items;
with Files.Commands.Status;
with Ada.Numerics.Float_Random;
with Ada.Strings.Unbounded;

with Hostkit.Fs;
with Guikit.Settings_Panel;

with Files.Desktop_Applications;
with Files.Breadcrumbs;
with Files.Folder_Tree;
with Guikit.Bidi;
with Guikit.Utf8.Editing;
with Files.Overlays.Command_Palette;
with Files.Overlays.Regexp_Helper;
with Files.Quick_Look.Preparation;
with Files.Regexp_Forms;
with Files.Model.Regexp_Helper;
with Files.Model.Command_Palette;
with Files.Model.Root_Selector;
with Files.Model.Settings_Pane;
with Files.Model.Tree_Panel;
with Files.Model.Pasting;
with Files.Model.Rename;
with Files.Model.Context_Menu;
with Files.Model.Label_Picker;
with Files.Model.Listing_Totals;
with Files.Model.Playback;
with Files.Model.Printing;
with Files.Settings.Open_Actions;
with Files.Settings.Own_Commands;
with Files.Settings.Path_References;
with Files.Model.Recent;
with Files.Settings.Storage;
with Files.Refresh;

package body Files.Controller is
   use Ada.Strings.Unbounded;
   use type Files.Commands.Command_Id;
   use type Files.Input_Actions.Grid_Move;
   use type Files.Input_Actions.Input_Action_Kind;
   use type Files.Input_Actions.Scroll_Target;
   use type Files.File_System_Types.Root_Kind;
   use type Files.Model.Palette_Mode;
   use type Files.Model.Tree_Pick_Mode;
   use type Files.Operation_Results.Operation_Status;
   use type Files.UI_Types.Focus_Target;
   use type Guikit.Input.Key_Code;
   use type Guikit.Input.Modifier_Set;
   use type Guikit.Input.Navigation_Direction;

   function Empty_Operation return Files.Operation_Results.Operation_Result is
   begin
      return
        (Status    => Files.Operation_Results.Operation_Disabled,
         Error_Key => Null_Unbounded_String,
         Path      => Null_Unbounded_String,
         Action    => Files.Settings.Open_Actions.Make_Action ("", Files.Settings.String_Vectors.Empty_Vector),
         others    => <>);
   end Empty_Operation;

   --  Favorites are folder tree roots: a tree already seeded is seeded again
   --  when the favorites list differs between Before and Settings. Every
   --  settings commit does this; a caller that replaces the settings another
   --  way (adopting another window's) calls it.
   procedure Follow_Favorites
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model) is separate;

   --  After a change to settings the open settings pane edits (any change
   --  this window put in force -- Apply_Unsaved -- or another window's or
   --  another process's, taken in): the pane shows the new values, its
   --  next save cannot write the old ones back, and it takes the file to
   --  hold Settings now (Files.Overlays.Settings_Form.Mark_Saved). Nothing
   --  when the pane is closed.
   --
   --  @param Model Window whose pane follows.
   --  @param Before The settings before the change.
   --  @param Settings The settings now live.
   procedure Refresh_Open_Pane
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model) is separate;

   --  Bring the items shown in line with the hidden filter and the type and
   --  icon maps of Settings, changed from Before: items carry them from when
   --  the folder was read. Search results, which have no folder to read
   --  again (a reload would replace them with the folder), take them in
   --  place -- except hidden items shown again, which a search made with
   --  them hidden never found: it is searched again; a folder is read
   --  again, keeping the folder sizes (only a refresh the user asks for
   --  measures them again). Nothing else in the settings changes what is
   --  listed.
   --
   --  @return The reload's result (a failure is in the error line), or an
   --  empty result when nothing needed reading.
   function Follow_Listing_Settings
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Operation_Results.Operation_Result is separate;

   --  Make settings that replaced Before -- another window's, or another
   --  process's taken in by a save -- in force in this window: the open
   --  pane follows (Refresh_Open_Pane), an open palette lists its commands
   --  again (a shortcut rebound elsewhere), the folder tree follows the
   --  favorites, the sort is applied, and the listing is read again (or
   --  search results reclassified in place) when what it lists or how it
   --  names types changed (hidden files, filetype or icon mappings) --
   --  unless Follow_Listing is False.
   --
   --  @param Model This window's model.
   --  @param Before The settings before.
   --  @param Settings The settings now live.
   --  @param Follow_Listing False leaves the listing to the caller, who
   --    follows it once its own write has set the error line (a settings
   --    command: Finish_Save).
   procedure Take_In_Settings
     (Model          : in out Files.Model.Window_Model;
      Before         : Files.Settings.Settings_Model;
      Settings       : Files.Settings.Settings_Model;
      Follow_Listing : Boolean := True) is separate;

   --  Answer the open paste conflict.
   --
   --  @param Model Window model to update.
   --  @param Settings Settings model used by the paste.
   --  @param Choice What to do with the conflicting item.
   --  @return Controller result with the paste's outcome.
   function Handle_Conflict_Choice
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Operations.Paste.Conflict_Choice)
      return Controller_Result;

   --  Flip whether the open paste conflict's answer applies to the rest.
   --
   --  @param Model Window model to update.
   --  @return Controller result.
   function Handle_Conflict_Apply_All_Toggle
     (Model : in out Files.Model.Window_Model)
      return Controller_Result;

   --  Put After's shortcuts in force when they are not Before's: the one
   --  way settings in force reach the live keymap after startup.
   procedure Follow_Shortcuts
     (Before : Files.Settings.Settings_Model;
      After  : in out Files.Settings.Settings_Model) is separate;

   --  How far a settings change put in force is followed in the window:
   --  everything Take_In_Settings follows (a change taken in from elsewhere,
   --  a held key stepping the pane); all that but the listing, which the
   --  caller follows once its write has set the error line (a settings
   --  command's write taking in another process's change: one read, not
   --  one here made stale by the line and another after it); the
   --  favorites' tree roots and an open pane (the window's own edit); or
   --  nothing past the live keymap (a closing window, which may start no
   --  work: no read, no tree seeded).
   type Follow_Scope is (Follow_All, Follow_All_But_Listing, Follow_Own, Follow_None);

   --  Settings, just replaced from Before, put in force: their shortcuts
   --  made the live keymap, the change noted on the window's settings
   --  revision, then followed as far as Scope says. Both ways a window's
   --  settings change in it -- a change decided (Apply_Unsaved) and one a
   --  save took in (Persisted) -- run these steps, in this order. Adopting
   --  another window's settings (Adopt_Shared_Settings) is the deliberate
   --  exception: it skips the keymap, which is the process's and already
   --  in force from the window that changed it, and the revision note,
   --  which would have the windows share the change back and forth.
   procedure Put_In_Force
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : in out Files.Settings.Settings_Model;
      Scope    : Follow_Scope) is
   begin
      Follow_Shortcuts (Before, Settings);
      Files.Model.Note_Settings_Changed (Model);
      case Scope is
         when Follow_All =>
            Take_In_Settings (Model, Before, Settings);
         when Follow_All_But_Listing =>
            Take_In_Settings (Model, Before, Settings, Follow_Listing => False);
         when Follow_Own =>
            Follow_Favorites (Model, Before, Settings);
            Refresh_Open_Pane (Model, Before, Settings);
         when Follow_None =>
            null;
      end case;
   end Put_In_Force;

   --  Save already-applied settings (Files.Settings.Storage.Persist) and
   --  apply the outcome to this window: settings the save took in (another
   --  process's change, or a rebind not saved before) are made in force
   --  here as in the other windows, which take them from here; a write
   --  that fails or is not durable is reported in the error line while the
   --  change stays applied. (A settings command's own durable save clears
   --  that line; a save following another operation leaves that
   --  operation's message.)
   --  What the save took in is followed as far as Taken_In says.
   function Persisted
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Taken_In      : Follow_Scope := Follow_All)
      return Files.Settings.Settings_Write_Result is separate;

   --  What a settings commit did: the write's result, and whether Updated
   --  said something new and is now the live settings.
   type Commit_Outcome is record
      Saved    : Files.Settings.Settings_Write_Result;
      Accepted : Boolean := False;
   end record;

   --  Put Updated in force without writing the file: the one decision every
   --  settings change takes (Files.Settings.Storage.Decide_Commit). A refused
   --  one is said in the error line and changes nothing -- the live keymap
   --  included; an accepted one replaces Settings, puts its shortcuts in
   --  force when they changed (the pane edits them in its draft only), is
   --  noted on the window's settings revision, and is
   --  followed as far as Scope says (Put_In_Force): the favorites' tree
   --  roots and an open pane, or everything Take_In_Settings follows (a
   --  held key stepping the pane, whose steps can change the listing), or
   --  nothing (a closing window). The caller writes the file: at once
   --  (Commit), or later (Persist_Settings, Persist_Held_Settings).
   function Apply_Unsaved
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Updated  : Files.Settings.Settings_Model;
      Scope    : Follow_Scope := Follow_Own)
      return Files.Settings.Storage.Commit_Decision is separate;

   --  The one settings commit: Apply_Unsaved, then the file written. An
   --  unchanged change counts as saved; a refused one is not written. Own
   --  is how far the change is followed (Apply_Unsaved's Scope), Taken_In
   --  how far what the write takes in is (Persisted's).
   function Commit
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String;
      Own           : Follow_Scope := Follow_Own;
      Taken_In      : Follow_Scope := Follow_All)
      return Commit_Outcome is separate;

   function Commit_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String)
      return Files.Settings.Settings_Write_Result is
   begin
      return Commit (Model, Settings, Updated, Settings_Path).Saved;
   end Commit_Settings;

   procedure Commit_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean) is
   begin
      Accepted := Commit (Model, Settings, Updated, Settings_Path).Accepted;
   end Commit_Settings;

   --  An open settings pane shows Settings as saved: its draft brought up to
   --  what the file holds -- each mapping editor still on the entry it was
   --  on, a row just added and not yet filled in kept (rebuilding the draft
   --  from the settings alone would send every group back to its first
   --  entry) -- and Settings counted saved, for the pane's next change.
   procedure Show_Saved_In_Pane
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      if Files.Model.Settings_Pane.Is_Open (Model) then
         Files.Overlays.Settings_Form.Set_Draft
           (Model, Files.Settings.Drafts.Draft_After_Save (Files.Model.Settings_Pane.Draft_Of (Model), Settings));
         Files.Overlays.Settings_Form.Mark_Saved (Model, Settings);
      end if;
   end Show_Saved_In_Pane;

   --  Settings with Moves (renames, moves, removals) applied to the stored
   --  favorites, labels and recent paths; True when any stored path changed.
   function With_Moves
     (Updated : in out Files.Settings.Settings_Model;
      Moves   : Files.Types.Path_Move_Vectors.Vector)
      return Boolean
   is
      Changed : Boolean;
   begin
      Files.Settings.Path_References.Follow_Path_Moves (Updated, Moves, Changed);
      return Changed;
   end With_Moves;

   --  Moves with every entry made the removal of the path it left: what a
   --  settings file too full to follow a move to its longer path does
   --  instead. The old path is gone either way, and a label or favorite
   --  left on it would pass to whatever is made there next; forgetting
   --  only shrinks the file, so it always fits.
   function Forgetting
     (Moves : Files.Types.Path_Move_Vectors.Vector)
      return Files.Types.Path_Move_Vectors.Vector
   is
      Result : Files.Types.Path_Move_Vectors.Vector;
   begin
      for Move of Moves loop
         Result.Append
           (Files.Types.Path_Move'
              (From => Move.From, To => Ada.Strings.Unbounded.Null_Unbounded_String, Kind => Files.Types.Removed));
      end loop;
      return Result;
   end Forgetting;

   --  After Moves were refused (the error line says the file is full):
   --  the paths they left forgotten, in one write of their own. The queue
   --  is not refilled -- a move that does not fit would be refused again
   --  with every later save.
   procedure Forget_Refused_Moves
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Moves         : Files.Types.Path_Move_Vectors.Vector;
      Own           : Follow_Scope := Follow_Own;
      Taken_In      : Follow_Scope := Follow_All)
   is
      Forgotten : Files.Settings.Settings_Model := Settings;
      Outcome   : Commit_Outcome;
      pragma Unreferenced (Outcome);
   begin
      if With_Moves (Forgotten, Forgetting (Moves)) then
         Outcome := Commit (Model, Settings, Forgotten, Settings_Path, Own => Own, Taken_In => Taken_In);
      end if;
   end Forget_Refused_Moves;

   function With_Folder_Favorite_Toggled
     (Model    : Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Files.Settings.Settings_Model
   is
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      if Files.Model.Current_Path (Model) /= "" then
         Files.Settings.Path_References.Toggle_Favorite_Path (Updated, Files.Model.Current_Path (Model));
      end if;
      return Updated;
   end With_Folder_Favorite_Toggled;

   procedure Forget_Gone_Favorites
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
   is
      Any : Boolean := False;
   begin
      --  The usual case first, and it touches nothing: no favorite is gone.
      for Path of Files.Settings.Path_References.Favorite_Paths (Settings) loop
         if Files.Operations.Tree.Favorite_Is_Gone (To_String (Path)) then
            Any := True;
            exit;
         end if;
      end loop;
      if not Any then
         return;
      end if;

      declare
         Updated  : Files.Settings.Settings_Model := Settings;
         Accepted : Boolean;
      begin
         for Path of Files.Settings.Path_References.Favorite_Paths (Settings) loop
            if Files.Operations.Tree.Favorite_Is_Gone (To_String (Path)) then
               Files.Settings.Path_References.Toggle_Favorite_Path (Updated, To_String (Path));
            end if;
         end loop;
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
         if Accepted and then Files.Model.Root_Selector.Is_Open (Model) then
            Files.Model.Root_Selector.Open (Model, Files.Operations.Tree.Root_Entries_With_Favorites (Settings));
         end if;
      end;
   end Forget_Gone_Favorites;

   procedure Toggle_Folder_Favorite
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean) is
   begin
      Accepted := False;
      if Files.Model.Input_Owning_Overlay_Is_Open (Model) then
         return;
      end if;
      Commit_Settings
        (Model, Settings, With_Folder_Favorite_Toggled (Model, Settings), Settings_Path, Accepted => Accepted);
   end Toggle_Folder_Favorite;

   procedure Label_Selection
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Label         : Files.Preference_Types.Color_Label;
      Accepted      : out Boolean)
   is
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      Files.Settings.Path_References.Set_Labels (Updated, Files.Model.Selection.Selected_Paths (Model), Label);
      Files.Model.Label_Picker.Close (Model);
      Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
   end Label_Selection;

   procedure Set_Font_Size
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Size          : Positive;
      Save_Now      : Boolean;
      Accepted      : out Boolean)
   is separate;

   procedure Set_Icon_Zoom
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      View          : Files.Preference_Types.View_Mode;
      Zoom          : Files.Settings.Icon_Zoom_Percent;
      Save_Now      : Boolean;
      Accepted      : out Boolean)
   is
      use type Files.Settings.Storage.Commit_Decision;
      Zooms : Files.Settings.Icon_Zooms := Settings.Icon_Zoom;
   begin
      Accepted := False;
      if Zooms (View) = Zoom then
         return;
      end if;
      Zooms (View) := Zoom;
      declare
         Updated : constant Files.Settings.Settings_Model := (Settings with delta Icon_Zoom => Zooms);
      begin
         if Save_Now then
            Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
         else
            Accepted := Apply_Unsaved (Model, Settings, Updated) = Files.Settings.Storage.Commit_Accepted;
            if Accepted then
               Files.Model.Defer_Held_Save (Model);
            end if;
         end if;
      end;
   end Set_Icon_Zoom;

   procedure Show_Theme
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Theme    : Files.Settings.Theme_Choice)
   is
      Decision : constant Files.Settings.Storage.Commit_Decision :=
        Apply_Unsaved (Model, Settings, (Settings with delta Theme => Theme));
      pragma Unreferenced (Decision);
   begin
      null;
   end Show_Theme;

   procedure Resize_Column
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      Width    : Natural;
      Changed  : out Boolean)
   is
      use type Files.Settings.Storage.Commit_Decision;
      Updated : constant Files.Settings.Settings_Model := Files.Settings.With_Column_Width (Settings, Column, Width);
   begin
      Changed := Apply_Unsaved (Model, Settings, Updated) = Files.Settings.Storage.Commit_Accepted;
   end Resize_Column;

   procedure Reorder_Column
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Column        : Files.Preference_Types.Detail_Column;
      To_Index      : Files.Preference_Types.Detail_Column_Index;
      Accepted      : out Boolean)
   is
      use type Files.Preference_Types.Detail_Column_Order;
      Updated : constant Files.Settings.Settings_Model := Files.Settings.With_Column_Order (Settings, Column, To_Index);
   begin
      Accepted := False;
      if Updated.Column_Order /= Settings.Column_Order then
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      end if;
   end Reorder_Column;

   function UI_State_Of (Model : Files.Model.Window_Model) return UI_State is
     (View      => Files.Model.View_Mode_Of (Model),
      Sort      => Files.Model.Sort_Field_Of (Model),
      Ascending => Files.Model.Sort_Is_Ascending (Model),
      Info      => Files.Model.Info_Pane.Info_Pane_Is_Open (Model));

   procedure Persist_UI_State
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Before        : UI_State;
      Accepted      : out Boolean)
   is separate;

   procedure Advance_Foreground_Job
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Steps         : Positive) is
   begin
      if not Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         return;
      end if;
      declare
         Progress : constant Files.Operation_Results.Operation_Result :=
           Files.Job_Drivers.Foreground.Advance (Model, Settings, Steps);
         pragma Unreferenced (Progress);
         Followed : constant Boolean := Follow_Path_Moves (Model, Settings, Settings_Path);
         pragma Unreferenced (Followed);
      begin
         Files.Job_Drivers.Foreground.Begin_Waiting (Model, Settings);
      end;
   end Advance_Foreground_Job;

   procedure Cancel_Folder_Scan (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Folder_Sizes.Update_Scan (Model, Files.Folder_Size.Measuring.Abandon'Access);
   end Cancel_Folder_Scan;

   procedure Release_Jobs (Model : in out Files.Model.Window_Model) is separate;

   --  An operation helper still running as its window closes is asked to
   --  stop, then polled to its end for about as long as a worker task is
   --  waited for at exit (Files.Timing.Stop_Polls): what it renamed, moved
   --  or removed before it stopped is read from its outcome and queued as
   --  path moves, its journal merged into the history the window releases
   --  next. One that does not end in that time is left to Release_Jobs.
   procedure Finish_Stopped_Operation
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
   is
      use type Files.Model.Foreground_Job_Kind;
      Step : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Step);
   begin
      if Files.Model.Jobs.Foreground_Job (Model) /= Files.Model.Operation_Job then
         return;
      end if;
      Files.Job_Drivers.Foreground.Cancel (Model);
      for Poll in 1 .. Files.Timing.Stop_Polls loop
         Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         exit when not Files.Model.Jobs.Foreground_Job_Is_Active (Model);
         delay Files.Timing.Stop_Poll_Interval;
      end loop;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Controller");
   end Finish_Stopped_Operation;

   procedure End_Window
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Width         : Natural;
      Height        : Natural;
      Dragged       : Boolean := False)
   is separate;

   function Follow_Path_Moves
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Boolean
   is
      Moves    : constant Files.Types.Path_Move_Vectors.Vector := Files.Model.Recent.Take_Path_Moves (Model);
      Updated  : Files.Settings.Settings_Model := Settings;
      Accepted : Boolean := False;
   begin
      if With_Moves (Updated, Moves) then
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
         if not Accepted then
            Forget_Refused_Moves (Model, Settings, Settings_Path, Moves);
         end if;
      end if;
      return Accepted;
   end Follow_Path_Moves;

   procedure Note_Recent_Opens
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean)
   is separate;

   procedure Finish_Dispatch
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Accepted      : out Boolean) is
   begin
      Note_Recent_Opens (Model, Settings, Settings_Path, Accepted);
      Files.Refresh.Ensure_Selected_Item_Extra (Model, Settings.Show_Hidden_Files);
   end Finish_Dispatch;

   procedure Adopt_Shared_Settings
     (Model    : in out Files.Model.Window_Model;
      Settings : in out Files.Settings.Settings_Model;
      Shared   : Files.Settings.Settings_Model;
      Closing  : Boolean := False)
   is
      Before : constant Files.Settings.Settings_Model := Settings;
   begin
      Settings := Shared;
      if not Closing then
         Take_In_Settings (Model, Before, Settings);
      end if;
   end Adopt_Shared_Settings;

   procedure Persist_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
   is
      Saved : constant Files.Settings.Settings_Write_Result := Persisted (Model, Settings, Settings_Path);
      pragma Unreferenced (Saved);
   begin
      null;
   end Persist_Settings;

   procedure Persist_Held_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String) is separate;

   function Make_Result
     (Status    : Controller_Status;
      Command   : Files.Commands.Command_Id := Files.Commands.No_Command;
      Operation : Files.Operation_Results.Operation_Result := Empty_Operation)
      return Controller_Result is
   begin
      return
        (Status    => Status,
         Command   => Command,
         Operation => Operation,
         others    => <>);
   end Make_Result;

   --  The result of an action that may have left the model as it was:
   --  ignored when Unchanged, otherwise Changed.
   function Changed_Result
     (Unchanged : Boolean;
      Changed   : Controller_Status := Controller_Command_Executed)
      return Controller_Result
   is (Make_Result (if Unchanged then Controller_Ignored else Changed));

   --  The result of an action that moved a position or count from Old to
   --  Current: ignored when it stayed put, otherwise Changed.
   function Changed_Result
     (Old, Current : Natural;
      Changed      : Controller_Status := Controller_Command_Executed)
      return Controller_Result
   is (Changed_Result (Current = Old, Changed));

   function Successful_Command_Result
     (Command : Files.Commands.Command_Id)
      return Controller_Result
   is
      Operation : Files.Operation_Results.Operation_Result := Empty_Operation;
   begin
      Operation.Status := Files.Operation_Results.Operation_Success;
      return Make_Result (Controller_Command_Executed, Command, Operation);
   end Successful_Command_Result;

   --  What Close_Overlay_Command does, by its key (Escape unless rebound)
   --  or as a command: the overlay Escape closes on top is closed, else a
   --  focused field or an edit is cancelled, else there is nothing to do.
   function Close_Top_Or_Cancel
     (Model : in out Files.Model.Window_Model)
      return Controller_Result
   is
      Overlay : Files.Model.Input_Overlay;
   begin
      if not Files.Model.Has_Something_To_Close (Model) then
         return Make_Result (Controller_Ignored, Files.Commands.Close_Overlay_Command);
      elsif Files.Model.Escape_Overlay (Model, Overlay) then
         Files.Model.Close_Overlay (Model, Overlay);
      elsif Files.Model.Filtering.Search_Is_Running (Model)
        and then Files.Model.Focus (Model) = Files.UI_Types.Focus_None
        and then not Files.Model.Rename.Is_Active (Model)
        and then not Files.Model.Creation.Temporary_Item_Is_Active (Model)
      then
         Files.Refresh.Stop_Search (Model);
      elsif Files.Model.Search_Bar.Escape_Closes (Model) then
         Files.Model.Search_Bar.Toggle (Model);
      else
         Files.Model.Cancel_Focus_Or_Edit (Model);
      end if;
      return Successful_Command_Result (Files.Commands.Close_Overlay_Command);
   end Close_Top_Or_Cancel;

   function Confirm_Tree_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is separate;

   --  Open root Root_Index of the root selector: what a click on it and the
   --  open-selected command both do. The command may come from the palette,
   --  open over the selector, so the overlay checks are the caller's.
   function Open_Root
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Positive)
      return Controller_Result;

   --  Search the shown folder and what lies below it for what Command names:
   --  files that hold the same, the largest first, empty folders or broken
   --  links. The search bar is set to that and shown.
   function Find_Special
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Command  : Files.Commands.Command_Id)
      return Controller_Result;

   --  Search what was saved under Name, in the folder it was saved for: the
   --  folder shown, the search bar set as it was and shown, and the search
   --  run where it looks further than the folder itself. A folder that cannot
   --  be opened is said, and the window stays as it is.
   function Open_Saved_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Name     : String)
      return Controller_Result;

   --  Whether the open prompt for a saved search's name has an answer: a
   --  name no other search has, or the row that replaces the one that has it.
   function Search_Name_Is_Chosen (Model : Files.Model.Window_Model) return Boolean;

   function Disabled_Command_Result
     (Id    : Files.Commands.Command_Id;
      Model : in out Files.Model.Window_Model)
      return Controller_Result
 is separate;

   procedure Scroll_Palette_Selection
     (Model : in out Files.Model.Window_Model;
      Lines : Integer) is
   begin
      --  Wheel: a positive Lines advances (scrolls down) the selection.
      Files.Model.Command_Palette.Move_Selection (Model, Lines);
   end Scroll_Palette_Selection;

   procedure Replace_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String) is separate;

   function Append_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String)
      return Controller_Result
 is separate;

   function Paste_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String)
      return Controller_Result
   is separate;

   type Delete_Direction is (Delete_Backward, Delete_Forward);

   --  Delete the character, or By_Word the word, before (Delete_Backward) or
   --  after the caret of the focused text input; for rename, at every
   --  synchronized caret. Both go through Guikit.Utf8.Editing.Delete_At.
   --
   --  @param Model Window model to update.
   --  @param Direction Which side of the caret to delete.
   --  @param By_Word Whether to delete to a word boundary.
   --  @return Controller result indicating whether text changed.
   function Delete_Focused_Text
     (Model     : in out Files.Model.Window_Model;
      Direction : Delete_Direction;
      By_Word   : Boolean)
      return Controller_Result
 is separate;

   --  Forward declaration: the reveal helper is defined alongside the other
   --  navigation helpers below, but Run_Command routes to it above them.
   function Reveal_Selected_Item
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result;

   --  Open the diff window (Files.Diffing.Start_Window) for the two selected
   --  files, the first listed on the left.
   function Compare_Selected_Files (Model : in out Files.Model.Window_Model) return Controller_Result;

   --  Show how two folders differ, as a text in a window of its own.
   function Show_Differences
     (Model : in out Files.Model.Window_Model;
      Left  : String;
      Right : String;
      Found : Files.Folder_Differences.Comparison) return Controller_Result;

   --  Begin to extract the text of the selected files (Files.Extracting) and
   --  have the window layer open a window for it.
   function Extract_Text (Model : in out Files.Model.Window_Model) return Controller_Result;

   --  Open the selected folder, or the one shown, in a new window with the
   --  administrator's rights (Hostkit.Elevation), after the host asks.
   function Open_As_Administrator (Model : in out Files.Model.Window_Model) return Controller_Result;

   --  Run a pure model command: one whose whole effect is window-model state.
   --  Only Run_Command calls this, after the command entry has checked
   --  Is_Enabled; every other command is executed there.
   --
   --  @param Id Pure command identifier.
   --  @param Model Window model to mutate.
   procedure Execute_Pure_Command
     (Id    : Files.Commands.Pure_Command_Id;
      Model : in out Files.Model.Window_Model)
   is separate;

   --  Preview the next of the folder's pictures, selecting it; nothing when
   --  it has none.
   procedure Preview_Next_Picture (Model : in out Files.Model.Window_Model; From_Selected : Boolean := False) is
      Next : constant Natural := Files.Model.Selection.Next_Picture (Model, From_Selected);
   begin
      if Next > 0 then
         Files.Model.Selection.Select_Visible (Model, Next);
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      end if;
   end Preview_Next_Picture;

   procedure Advance_Slideshow (Model : in out Files.Model.Window_Model; Now : Ada.Real_Time.Time) is
   begin
      if Files.Model.Quick_Look.Slide_Is_Due (Model, Now) then
         Preview_Next_Picture (Model);
      end if;
   end Advance_Slideshow;

   procedure Advance_Songs (Model : in out Files.Model.Window_Model) is
      use type Files.Sound_Types.Song_Repeat;

      --  Any of the folder's songs that was not heard yet.
      function Any_Other return Natural is
         Chance : Ada.Numerics.Float_Random.Generator;
      begin
         Ada.Numerics.Float_Random.Reset (Chance);
         return
           Files.Model.Selection.Shuffled_Sound
             (Model, Files.Model.Playback.Heard (Model),
              Natural (Float'Floor (Ada.Numerics.Float_Random.Random (Chance) * 1_000_000.0)));
      end Any_Other;

      Around : constant Boolean := Files.Model.Playback.Repeats (Model) = Files.Sound_Types.Repeat_Folder;
      Due    : Boolean;
      Next   : Natural := 0;
   begin
      Files.Model.Playback.Take_Next_Due (Model, Due);
      if Due and then Files.Model.Playback.Shuffles (Model) then
         Next := Any_Other;
         if Next = 0 and then Around then
            Files.Model.Playback.Begin_Round (Model);
            Next := Any_Other;
         end if;
      end if;
      if Due and then Next = 0 and then (Around or else not Files.Model.Playback.Shuffles (Model)) then
         Next := Files.Model.Selection.Next_Sound (Model, Around);
      end if;
      if Next > 0 then
         Files.Model.Selection.Select_Visible (Model, Next);
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         Files.Model.Playback.Begin_Once_Known (Model);
      end if;
   end Advance_Songs;

   --  Run one of the user's own commands on the selected items, in the folder
   --  shown.
   function Run_Own_Line
     (Model   : in out Files.Model.Window_Model;
      Item    : Files.Settings.Own_Command)
      return Files.Operation_Results.Operation_Result is
     (Files.Operations.Opening.Launch_Application
        (Model,
         (Name              => Item.Name,
          Exec              =>
            To_Unbounded_String
              (Files.Settings.Own_Commands.Exec_Of (To_String (Item.Line), Hostkit.Fs.Separator)),
          Working_Directory =>
            To_Unbounded_String
              (if Files.Model.Recent.In_Recent_View (Model) then Files.Model.Home_Path (Model)
               else Files.Model.Current_Path (Model)),
          others            => <>),
         Files.Model.Selection.Outermost_Paths (Model)));

   --  Run an enabled command that needs no settings path: the one table
   --  of what each command does. Its callers have checked enablement.
   function Run_Command
     (Id        : Files.Commands.Non_Settings_Command_Id;
      Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result
 is separate;

   function Execute_Non_Settings_Command
     (Id        : Files.Commands.Command_Id;
      Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result is
   begin
      if not Files.Commands.Status.Is_Enabled (Id, Model) then
         return Disabled_Command_Result (Id, Model);
      elsif Files.Commands.Requires_Settings_Path (Id) then
         --  Reported, not applied: changing the settings file needs its path.
         return Make_Result (Controller_Needs_Settings_Path, Id);
      end if;
      return Run_Command (Id, Model, Settings, Modifiers);
   end Execute_Non_Settings_Command;

   --  A settings write that went through (Saved: durable) clears what an
   --  earlier one reported. Its callers clear before the listing follows: a
   --  read the follow starts keeps the line it starts with, and a line
   --  cleared after it would make that read stale (thrown away and started
   --  again) and wipe the notice an in-place search sets. A search's notice
   --  is about the results shown, not an earlier write: it stays while they
   --  do (a search run again says its own).
   procedure Clear_Write_Error
     (Model : in out Files.Model.Window_Model;
      Saved : Files.Settings.Settings_Write_Result) is
   begin
      if Saved.Success and then Saved.Durable
        and then not (Files.Model.Filtering.Search_Results_Are_Active (Model)
                      and then Files.File_System.Search.Is_Notice (Files.Model.Last_Error_Key (Model)))
      then
         Files.Model.Set_Error (Model, "");
      end if;
   end Clear_Write_Error;

   --  Operation, a settings command's result, says how its write went:
   --  succeeded or failed, the settings file, and the write's error.
   procedure Note_Saved
     (Operation : in out Files.Operation_Results.Operation_Result;
      Saved     : Files.Settings.Settings_Write_Result) is
   begin
      Operation.Status :=
        (if Saved.Success then Files.Operation_Results.Operation_Success else Files.Operation_Results.Operation_Failed);
      Operation.Path := Saved.Path;
      Operation.Error_Key := Saved.Error_Key;
   end Note_Saved;

   --  How a settings command's accepted write ends, wherever it was made
   --  (Apply_Settings_Change, Save_Settings): the error line cleared of
   --  what an earlier write reported (Clear_Write_Error), then the listing
   --  following what the change -- and anything the write took in, which
   --  the write left to this (Follow_All_But_Listing) -- did to what it
   --  lists, once: Follow_Listing_Settings from Before. The result is the
   --  listing's failure, or the write's outcome (Note_Saved).
   function Finish_Save
     (Model    : in out Files.Model.Window_Model;
      Before   : Files.Settings.Settings_Model;
      Settings : Files.Settings.Settings_Model;
      Saved    : Files.Settings.Settings_Write_Result)
      return Files.Operation_Results.Operation_Result
   is
      Operation : Files.Operation_Results.Operation_Result;
   begin
      Clear_Write_Error (Model, Saved);
      Operation := Follow_Listing_Settings (Model, Before, Settings);
      if Operation.Status /= Files.Operation_Results.Operation_Failed then
         Note_Saved (Operation, Saved);
      end if;
      return Operation;
   end Finish_Save;

   function Save_Settings
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
 is separate;

   --  A settings command's change, through Commit_Settings, with the save's
   --  outcome in the result. A change that was taken and alters what is
   --  listed (the hidden filter) is followed as every other settings change
   --  is: Follow_Listing_Settings.
   function Apply_Settings_Change
     (Id            : Files.Commands.Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Updated       : Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is
      Before    : constant Files.Settings.Settings_Model := Settings;
      Operation : Files.Operation_Results.Operation_Result := Empty_Operation;
      Outcome   : constant Commit_Outcome :=
        Commit (Model, Settings, Updated, Settings_Path, Taken_In => Follow_All_But_Listing);
   begin
      --  A change that was taken (Settings now holds Updated) ends as every
      --  settings command's write does (Finish_Save); one that wrote
      --  nothing (unchanged, or refused) leaves the error line and the
      --  listing alone.
      if Outcome.Accepted then
         Operation := Finish_Save (Model, Before, Settings, Outcome.Saved);
      else
         Note_Saved (Operation, Outcome.Saved);
      end if;
      return Make_Result (Controller_Command_Executed, Id, Operation);
   end Apply_Settings_Change;

   function Toggle_Hidden_Files
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      Updated.Show_Hidden_Files := not Updated.Show_Hidden_Files;
      return
        Apply_Settings_Change
          (Files.Commands.Toggle_Hidden_Files_Command, Model, Settings, Updated, Settings_Path);
   end Toggle_Hidden_Files;

   --  Flip the Show_File_Extensions setting and persist it. Display-only: the
   --  item list is unchanged, so there is no directory reload; the next
   --  Build_Snapshot carries the new flag and rebuilds the frame on its own.
   --
   --  @param Model Window model to update.
   --  @param Settings Live settings model whose extension flag is flipped.
   --  @param Settings_Path Central settings file path.
   --  @return Controller result with persistence operation details.
   function Toggle_Show_Extensions
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      Updated.Show_File_Extensions := not Updated.Show_File_Extensions;
      return
        Apply_Settings_Change
          (Files.Commands.Toggle_Show_Extensions_Command, Model, Settings, Updated, Settings_Path);
   end Toggle_Show_Extensions;

   function Toggle_Free_Space_Display
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
 is separate;

   --  Save, rename or remove a saved search. Saving and renaming ask for the
   --  name first: they open the prompt, and carry on once it is answered.
   --  Ask which of the user's own commands to run or to forget, and, asked
   --  with the prompt open, do it: one that was typed is kept once it ran.
   function Change_Own_Commands
     (Id            : Files.Commands.Settings_Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result is separate;

   function Change_Saved_Searches
     (Id            : Files.Commands.Settings_Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result is separate;

   function Apply_Settings_Command
     (Id            : Files.Commands.Settings_Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is separate;

   function Complete_Settings_Command
     (Reported      : Controller_Result;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result is
   begin
      if Reported.Status = Controller_Needs_Settings_Path then
         return Apply_Settings_Command (Reported.Command, Model, Settings, Settings_Path);
      end if;
      return Reported;
   end Complete_Settings_Command;

   --  What the search bar chooses put in force: the shown folder's items
   --  narrowed by it, or, where it searches further, the search run when it
   --  asks for anything; going back to the shown folder brings its items back.
   function Choose_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Filter_Terms.Choices)
      return Controller_Result is separate;

   function Handle_Search_Control
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Which    : Files.Search_Bar.Control)
      return Controller_Result is separate;

   function Handle_Search_Option
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Option   : Positive)
      return Controller_Result
   is
      use type Files.Model.Input_Overlay;
      Which : constant Files.Search_Bar.Menu := Files.Model.Search_Bar.Menu_Of (Model);
      Top   : Files.Model.Input_Overlay;
   begin
      if not Files.Model.Topmost_Overlay (Model, Top)
        or else Top /= Files.UI_Types.Search_Menu_Overlay
        or else Option > Files.Search_Bar.Option_Count (Which)
      then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Model.Search_Bar.Close_Menu (Model);
      return Choose_Search
        (Model, Settings, Files.Search_Bar.Choosing (Files.Model.Filtering.Choices_Of (Model), Which, Option));
   end Handle_Search_Option;

   function Handle_Permission_Toggle
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Bit      : Natural)
      return Controller_Result is
   begin
      if not Files.Model.Info_Pane.Info_Pane_Is_Open (Model)
        or else Files.Model.Input_Owning_Overlay_Is_Open (Model)
        or else Bit > 8
      then
         return Make_Result (Controller_Ignored);
      end if;
      return Make_Result
        (Controller_Command_Executed,
         Operation => Files.Operations.Metadata.Toggle_Permission_Bit (Model => Model, Bit => Bit,
                                                                       Settings => Settings));
   end Handle_Permission_Toggle;

   function Handle_Ownership_Edit
     (Model : in out Files.Model.Window_Model;
      Group : Boolean)
      return Controller_Result is
   begin
      if not Files.Model.Info_Pane.Info_Pane_Is_Open (Model)
        or else Files.Model.Input_Owning_Overlay_Is_Open (Model)
      then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Operations.Metadata.Focus_Ownership_Input (Model, Editing_Group => Group);
      return Make_Result (Controller_Text_Updated);
   end Handle_Ownership_Edit;

   function Handle_Conflict_Choice
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Operations.Paste.Conflict_Choice)
      return Controller_Result
   is
      Answered : Controller_Result;
   begin
      if not Files.Model.Pasting.Conflict_Is_Active (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      Answered :=
        Make_Result
          (Controller_Command_Executed,
           Operation =>
             Files.Operations.Paste.Resolve_Paste_Conflict
               (Model     => Model,
                Settings  => Settings,
                Choice    => Choice,
                Apply_All => Files.Model.Pasting.Conflict_Apply_All (Model)));
      --  Cancelled, or over already: those that waited for it go on.
      Files.Job_Drivers.Foreground.Begin_Waiting (Model, Settings);
      return Answered;
   end Handle_Conflict_Choice;

   function Handle_Conflict_Apply_All_Toggle
     (Model : in out Files.Model.Window_Model)
      return Controller_Result is
   begin
      if not Files.Model.Pasting.Conflict_Is_Active (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Model.Pasting.Toggle_Conflict_Apply_All (Model);
      return Make_Result (Controller_Command_Executed);
   end Handle_Conflict_Apply_All_Toggle;

   function Handle_Conflict_Button
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Button   : Files.Input_Actions.Conflict_Button_Kind)
      return Controller_Result
   is
      use Files.Input_Actions;
   begin
      case Button is
         when Conflict_Button_Replace =>
            return Handle_Conflict_Choice (Model, Settings, Files.Operations.Paste.Choice_Replace);
         when Conflict_Button_Skip =>
            return Handle_Conflict_Choice (Model, Settings, Files.Operations.Paste.Choice_Skip);
         when Conflict_Button_Rename =>
            return Handle_Conflict_Choice (Model, Settings, Files.Operations.Paste.Choice_Rename);
         when Conflict_Button_Cancel =>
            return Handle_Conflict_Choice (Model, Settings, Files.Operations.Paste.Choice_Cancel);
         when Conflict_Button_Apply_All =>
            return Handle_Conflict_Apply_All_Toggle (Model);
         when No_Conflict_Button =>
            return Make_Result (Controller_Ignored);
      end case;
   end Handle_Conflict_Button;

   function Handle_Print_Button
     (Model  : in out Files.Model.Window_Model;
      Button : Files.Print_Types.Print_Button_Kind)
      return Controller_Result is
   begin
      if not Files.Model.Printing.Dialog (Model).Open
        or else Files.Print_Types."=" (Button, Files.Print_Types.No_Print_Button)
      then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Model.Printing.Press (Model, Button);
      return Make_Result (Controller_Text_Updated);
   end Handle_Print_Button;

   function Toggle_Foreground_Job_Pause (Model : in out Files.Model.Window_Model) return Controller_Result is
   begin
      if not Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Job_Drivers.Foreground.Set_Paused (Model, not Files.Model.Jobs.Is_Paused (Model));
      return Make_Result (Controller_Text_Updated);
   end Toggle_Foreground_Job_Pause;

   function Handle_Foreground_Job_Cancel
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result is
   begin
      if not Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      Files.Job_Drivers.Foreground.Cancel (Model);
      return Make_Result
        (Controller_Command_Executed, Operation => Files.Job_Drivers.Foreground.Advance (Model, Settings, 1));
   end Handle_Foreground_Job_Cancel;

   --  Reveal the single selected item by navigating to its parent directory and
   --  selecting it there, as a file favorite's click does. When the parent is
   --  empty or already the current directory the reveal is a safe no-op that
   --  reports success without navigating.
   function Reveal_Selected_Item
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is separate;

   function Show_Differences
     (Model : in out Files.Model.Window_Model;
      Left  : String;
      Right : String;
      Found : Files.Folder_Differences.Comparison) return Controller_Result
   is separate;

   function Compare_Selected_Files (Model : in out Files.Model.Window_Model) return Controller_Result
   is separate;

   function Extract_Text (Model : in out Files.Model.Window_Model) return Controller_Result
   is separate;

   function Open_As_Administrator (Model : in out Files.Model.Window_Model) return Controller_Result
   is separate;

   function Open_Root
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Positive)
      return Controller_Result is separate;

   function Handle_Root_Click
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Natural)
      return Controller_Result is
   begin
      if not Files.Model.Root_Selector.Is_Open (Model)
        or else Files.Model.Other_Input_Owning_Overlay_Is_Open (Model, Except => Files.UI_Types.Root_Selector_Overlay)
        or else Root_Index = 0
        or else Root_Index > Files.Model.Root_Selector.Count (Model)
      then
         return Make_Result (Controller_Ignored);
      end if;

      return Open_Root (Model, Settings, Positive (Root_Index));
   end Handle_Root_Click;

   function Handle_Breadcrumb_Click
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Segment_Index : Natural)
      return Controller_Result
   is separate;

   --  Whether a tree click on Node_Index is taken: the tree is open, no
   --  input-owning overlay but the destination picker (which is the tree
   --  itself) covers it, and the node exists.
   function Tree_Node_Accepts_Click
     (Model      : Files.Model.Window_Model;
      Node_Index : Natural)
      return Boolean is
     (Files.Model.Tree_Panel.Is_Open (Model)
      and then not Files.Model.Other_Input_Owning_Overlay_Is_Open (Model, Except => Files.UI_Types.Tree_Pick_Overlay)
      and then Node_Index in 1 .. Files.Model.Tree_Panel.Node_Count (Model));

   function Toggle_Tree_Node
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Node_Index : Natural)
      return Controller_Result is
   begin
      if not Tree_Node_Accepts_Click (Model, Node_Index)
        or else Files.Folder_Tree.Search_Name (Files.Model.Tree_Panel.Node_Path (Model, Node_Index)) /= ""
      then
         return Make_Result (Controller_Ignored);
      end if;
      if not Files.Model.Tree_Panel.Node_Is_Expanded (Model, Node_Index) then
         Files.Operations.Tree.Load_Tree_Children (Model, Settings, Node_Index);
      end if;
      Files.Model.Tree_Panel.Toggle_Expanded (Model, Node_Index);
      return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Empty_Operation);
   end Toggle_Tree_Node;

   function Activate_Tree_Node
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Node_Index : Natural)
      return Controller_Result
   is separate;

   --  Launch the chosen "Open With" application on the stored target paths, then
   --  close the palette. A detached launch has no application exit status, but
   --  preflight and process creation are still observable and are reported.
   function Launch_Application_Result
     (Model : in out Files.Model.Window_Model;
      App   : Files.Desktop_Applications.Application)
      return Controller_Result
   is
      Targets : constant Files.Types.String_Vectors.Vector :=
        Files.Model.Command_Palette.Open_With_Targets (Model);
   begin
      Files.Model.Command_Palette.Close (Model);
      return Make_Result
        (Controller_Command_Executed,
         Files.Commands.Open_With_Command,
         Files.Operations.Opening.Launch_Application (Model, App, Targets));
   end Launch_Application_Result;

   function Search_Name_Is_Chosen (Model : Files.Model.Window_Model) return Boolean is
      use type Files.Model.Prompt_Kind;
   begin
      return Files.Model.Command_Palette.Typed_Name (Model) /= ""
        and then (not Files.Model.Command_Palette.Name_Is_Taken (Model)
                  or else (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Save_Search
                           and then Files.Model.Command_Palette.Selected_Id (Model)
                             = Files.Overlays.Command_Palette.Replace_Row));
   end Search_Name_Is_Chosen;

   function Open_Saved_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Name     : String)
      return Controller_Result is separate;

   function Find_Special
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Command  : Files.Commands.Command_Id)
      return Controller_Result is separate;

   procedure Start_Saved_Search
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Name          : String)
   is
      Result   : constant Controller_Result := Open_Saved_Search (Model, Settings, Name);
      Accepted : Boolean;
   begin
      if Result.Status = Controller_Ignored then
         Files.Model.Set_Error (Model, "error.search.missing", Name);
      end if;
      Finish_Dispatch (Model, Settings, Settings_Path, Accepted);
   end Start_Saved_Search;

   --  Enter in a prompt: do what its first row says, if it can be done, and
   --  close it; otherwise leave it open as it is.
   function Answer_Prompt
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is separate;

   --  Act on the palette's highlighted command (from Command_Palette.Selected_Id):
   --  launch the application in Open-With mode, otherwise execute the command,
   --  closing the palette on success (except Open_With, which re-opens the
   --  palette in application-picker mode).
   function Activate_Palette_Command
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result
   is separate;

   function Toggle_Folder_In_Place
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Visible_Index : Natural)
      return Controller_Result is separate;

   function Step_In_Tree
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Right    : Boolean)
      return Controller_Result is separate;

   function Handle_Item_Click
     (Model         : in out Files.Model.Window_Model;
      Settings      : Files.Settings.Settings_Model;
      Visible_Index : Natural;
      Activate      : Boolean := False;
      Modifiers     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result is separate;

   function Handle_Item_Drop
     (Model        : in out Files.Model.Window_Model;
      Settings     : Files.Settings.Settings_Model;
      Target_Index : Natural;
      Modifiers    : Guikit.Input.Modifier_Set;
      Destination  : String := "")
      return Controller_Result is separate;

   --  External file drops have no overlay-specific destination, so every
   --  input-owning overlay blocks them rather than allowing a hidden filesystem
   --  mutation in the current directory.
   function Accepts_Drop_Import (Model : Files.Model.Window_Model) return Boolean is
     (not Files.Model.Input_Owning_Overlay_Is_Open (Model));

   function Handle_Drop_Import
     (Model        : in out Files.Model.Window_Model;
      Settings     : Files.Settings.Settings_Model;
      Source_Paths : Files.Types.String_Vectors.Vector;
      Mode         : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy)
      return Controller_Result
   is
      --  Route drops through the paste engine so a drag-and-drop import gets the
      --  same conflict dialog and resumable progress/cancel overlay as clipboard
      --  paste. From_Clipboard => False keeps a dropped move from clearing an
      --  unrelated clipboard selection on finalize.
      Operation : Files.Operation_Results.Operation_Result;
   begin
      if not Accepts_Drop_Import (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      Operation := Files.Operations.Paste.Begin_Paste
        (Model, Settings, Source_Paths, Mode, From_Clipboard => False);
      return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Operation);
   end Handle_Drop_Import;

   procedure Import_Pending_Drops
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Source   : in out Files.Drop_Events.Drop_Event_Source)
   is
      Drops : Files.Types.String_Vectors.Vector;
      Mode  : Files.File_System_Types.Drop_Import_Mode;
   begin
      --  More drops than the source could hold: what was dropped is not
      --  known in full, so none of it is imported.
      if Files.Drop_Events.Take_Overflow (Source) then
         Files.Model.Set_Error (Model, "error.drop.failed");
      elsif Files.Drop_Events.Has_Pending (Source) and then Accepts_Drop_Import (Model) then
         Files.Drop_Events.Take (Source, Drops, Mode);
         declare
            Result : constant Controller_Result := Handle_Drop_Import (Model, Settings, Drops, Mode);
            pragma Unreferenced (Result);
         begin
            null;
         end;
      end if;
   end Import_Pending_Drops;

   function Click_Palette_Row
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      X         : Integer;
      Y         : Integer;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result is
   begin
      if Files.Model.Command_Palette.Is_Open (Model)
        and then Files.Model.Command_Palette.Click (Model, X, Y)
      then
         return Activate_Palette_Command (Model, Settings, Modifiers);
      end if;
      return Make_Result (Controller_Ignored);
   end Click_Palette_Row;

   function Handle_Right_Click
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Target     : Files.Input_Actions.Right_Click_Target;
      Item_Index : Natural;
      X          : Natural;
      Y          : Natural)
      return Controller_Result is separate;

   procedure Close_Context_Menu (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Context_Menu.Close (Model);
   end Close_Context_Menu;

   procedure Select_Marquee_Rows
     (Model : in out Files.Model.Window_Model;
      Rows  : Files.Model.Selection.Visible_Index_List) is
   begin
      Files.Model.Search_Bar.Take_Keyboard (Model);
      Files.Model.Tree_Panel.Take_Keyboard (Model);
      Files.Model.Selection.Select_Visible_Set (Model, Rows);
   end Select_Marquee_Rows;

   --  How far Target is scrolled; 0 for a region without a position of
   --  its own (the palette scrolls its selection, Scroll_Palette_Selection).
   function Scroll_Position
     (Model  : Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target)
      return Natural is
     (case Target is
         when Files.Input_Actions.Scroll_Main_View     => Files.Model.Main_View_Scroll_Lines (Model),
         when Files.Input_Actions.Scroll_Info_Pane     => Files.Model.Info_Pane.Info_Pane_Scroll_Lines (Model),
         when Files.Input_Actions.Scroll_Tree_Panel    => Files.Model.Tree_Panel.Scroll_Rows (Model),
         when Files.Input_Actions.Scroll_Settings_Pane => Files.Model.Settings_Pane.Scroll_Offset (Model),
         when Files.Input_Actions.Scroll_Quick_Look    => Files.Model.Quick_Look.Scroll_Lines (Model),
         when Files.Input_Actions.Scroll_Preview_Down   => Files.Model.Quick_Look.Scroll_Y (Model),
         when Files.Input_Actions.Scroll_Preview_Across => Files.Model.Quick_Look.Scroll_X (Model),
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Command_Palette
            | Files.Input_Actions.Scroll_Regexp_Helper
            | Files.Input_Actions.Scroll_Preview_Image
            | Files.Input_Actions.Scroll_Root_Selector => 0);

   --  Scroll Target by Lines: executed when it moved, ignored when it was
   --  already at that end.
   function Scroll_Result
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Lines  : Integer)
      return Controller_Result
   is
      Old : constant Natural := Scroll_Position (Model, Target);
   begin
      case Target is
         when Files.Input_Actions.Scroll_Main_View     => Files.Model.Scroll_Main_View (Model, Lines);
         when Files.Input_Actions.Scroll_Info_Pane     => Files.Model.Info_Pane.Scroll_Info_Pane (Model, Lines);
         when Files.Input_Actions.Scroll_Tree_Panel    => Files.Model.Tree_Panel.Scroll (Model, Lines);
         when Files.Input_Actions.Scroll_Settings_Pane => Files.Model.Settings_Pane.Scroll (Model, Lines);
         when Files.Input_Actions.Scroll_Quick_Look    => Files.Model.Quick_Look.Scroll (Model, Lines);
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Command_Palette
            | Files.Input_Actions.Scroll_Regexp_Helper
            | Files.Input_Actions.Scroll_Preview_Down
            | Files.Input_Actions.Scroll_Preview_Across
            | Files.Input_Actions.Scroll_Preview_Image
            | Files.Input_Actions.Scroll_Root_Selector => null;
      end case;
      return Changed_Result (Old, Scroll_Position (Model, Target));
   end Scroll_Result;

   function Handle_Targeted_Scroll
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Lines  : Integer)
      return Controller_Result is separate;

   procedure Scroll_To
     (Model    : in out Files.Model.Window_Model;
      Target   : Files.Input_Actions.Scroll_Target;
      Position : Natural) is
   begin
      case Target is
         when Files.Input_Actions.Scroll_Main_View =>
            Files.Model.Set_Main_View_Scroll_Lines (Model, Position);
         when Files.Input_Actions.Scroll_Info_Pane =>
            Files.Model.Info_Pane.Set_Info_Pane_Scroll_Lines (Model, Position);
         when Files.Input_Actions.Scroll_Tree_Panel =>
            Files.Model.Tree_Panel.Set_Scroll_Rows (Model, Position);
         when Files.Input_Actions.Scroll_Quick_Look =>
            Files.Model.Quick_Look.Scroll (Model, Position - Files.Model.Quick_Look.Scroll_Lines (Model));
         when Files.Input_Actions.Scroll_Preview_Down =>
            Files.Model.Quick_Look.Scroll_Full_To (Model, Across => False, Position => Position);
         when Files.Input_Actions.Scroll_Preview_Across =>
            Files.Model.Quick_Look.Scroll_Full_To (Model, Across => True, Position => Position);
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Settings_Pane
            | Files.Input_Actions.Scroll_Command_Palette
            | Files.Input_Actions.Scroll_Regexp_Helper
            | Files.Input_Actions.Scroll_Preview_Image
            | Files.Input_Actions.Scroll_Root_Selector => null;
      end case;
   end Scroll_To;

   function Press_Overlay_Scrollbar
     (Model : in out Files.Model.Window_Model;
      X     : Integer;
      Y     : Integer)
      return Files.Input_Actions.Scroll_Target
   is
      Top   : Files.Model.Input_Overlay;
      Taken : Boolean := False;
   begin
      if Files.Model.Topmost_Overlay (Model, Top) then
         case Top is
            when Files.UI_Types.Settings_Pane_Overlay =>
               Taken := Files.Model.Settings_Pane.Press_Scrollbar (Model, X, Y);
            when Files.UI_Types.Regexp_Helper_Overlay =>
               Taken := Files.Model.Regexp_Helper.Press_Scrollbar (Model, X, Y);
            when Files.UI_Types.Command_Palette_Overlay =>
               Taken := Files.Model.Command_Palette.Press_Scrollbar (Model, X, Y);
            when others => null;
         end case;
      end if;
      return (if Taken then Files.Input_Actions.Overlay_Scroll_Target (Top) else Files.Input_Actions.No_Scroll_Target);
   end Press_Overlay_Scrollbar;

   procedure Drag_Overlay_Scrollbar
     (Model  : in out Files.Model.Window_Model;
      Target : Files.Input_Actions.Scroll_Target;
      Y      : Integer) is
   begin
      case Target is
         when Files.Input_Actions.Scroll_Settings_Pane   => Files.Model.Settings_Pane.Drag_Scrollbar (Model, Y);
         when Files.Input_Actions.Scroll_Regexp_Helper   => Files.Model.Regexp_Helper.Drag_Scrollbar (Model, Y);
         when Files.Input_Actions.Scroll_Command_Palette => Files.Model.Command_Palette.Drag_Scrollbar (Model, Y);
         when others                                     => null;
      end case;
   end Drag_Overlay_Scrollbar;

   procedure Reveal_Selection
     (Model   : in out Files.Model.Window_Model;
      Lines   : Natural;
      Current : Boolean := True) is
   begin
      Files.Model.Clear_Reveal (Model);
      if Current and then Lines /= Files.Model.Main_View_Scroll_Lines (Model) then
         Scroll_To (Model, Files.Input_Actions.Scroll_Main_View, Lines);
      end if;
   end Reveal_Selection;

   procedure Sync_Grouping
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      Files.Model.Sync_Grouping (Model, Settings);
      if Files.Model.Filtering.Asks_Kept (Model) then
         Files.Model.Filtering.Sync_Label
           (Model, Settings, Files.Label_Names.Named (Files.Model.Filtering.Label_Asked (Model)));
      end if;
   end Sync_Grouping;

   procedure Note_Key_Repeat
     (Model    : in out Files.Model.Window_Model;
      Repeated : Boolean) is
   begin
      Files.Model.Note_Held_Key_Repeat (Model, Repeated);
   end Note_Key_Repeat;

   procedure Set_Grid_Metrics
     (Model     : in out Files.Model.Window_Model;
      Columns   : Positive;
      Page_Rows : Positive) is
   begin
      Files.Model.Selection.Set_Grid_Columns (Model, Columns);
      Files.Model.Selection.Set_Page_Rows (Model, Page_Rows);
   end Set_Grid_Metrics;

   procedure Note_Full_Screen_Left (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Set_Full_Screen (Model, False);
   end Note_Full_Screen_Left;

   procedure Carry_Full_Screen (From, To : in out Files.Model.Window_Model) is
   begin
      Files.Model.Set_Full_Screen (To, Files.Model.Full_Screen (From));
      Files.Model.Set_Full_Screen (From, False);
   end Carry_Full_Screen;

   procedure Note_Other_Pane (Model : in out Files.Model.Window_Model; Split : Boolean; Other : String) is
   begin
      Files.Model.Tabs.Set_Other_Pane (Model, Split, Other);
   end Note_Other_Pane;

   procedure Reread_If_Changed (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model) is
      Ignored : constant Files.Operation_Results.Operation_Result :=
        Files.Operations.Refresh_If_Changed (Model, Settings);
   begin
      null;
   end Reread_If_Changed;

   procedure Ask_For_Tab (Model : in out Files.Model.Window_Model; Tab : Positive; Close : Boolean) is
   begin
      Files.Model.Tabs.Ask
        (Model,
         (Kind => (if Close then Files.Model.Tabs.Close_Tab_At else Files.Model.Tabs.Select_Tab),
          Path => Null_Unbounded_String,
          Tab  => Tab,
          others => <>));
   end Ask_For_Tab;

   procedure Ask_For_Tab_Move (Model : in out Files.Model.Window_Model; From : Positive; To : Positive) is
   begin
      Files.Model.Tabs.Ask (Model, (Kind => Files.Model.Tabs.Move_Tab, Tab => From, To => To, others => <>));
   end Ask_For_Tab_Move;

   procedure Ask_For_Tab_Window (Model : in out Files.Model.Window_Model; Tab : Positive) is
   begin
      Files.Model.Tabs.Ask (Model, (Kind => Files.Model.Tabs.Detach_Tab, Tab => Tab, others => <>));
   end Ask_For_Tab_Window;

   procedure Ask_For_Tab_Menu (Model : in out Files.Model.Window_Model; Tab : Positive; X, Y : Natural) is
   begin
      --  A menu open on this tab goes: the one asked for may be another tab's.
      Files.Model.Context_Menu.Close (Model);
      Files.Model.Tabs.Ask (Model, (Kind => Files.Model.Tabs.Tab_Menu, Tab => Tab, X => X, Y => Y, others => <>));
   end Ask_For_Tab_Menu;

   procedure Show_Tab_Drag
     (Model : in out Files.Model.Window_Model; Target : Natural; Window : Boolean; Joins : Boolean := False) is
   begin
      Files.Model.Tabs.Set_Drag (Model, Target, Window, Joins);
   end Show_Tab_Drag;

   procedure Bring_Back_Tab (Model : in out Files.Model.Window_Model; Kept : Files.Model.Tabs.Kept_Tab) is
   begin
      Files.Model.Tabs.Bring_Back (Model, Kept);
   end Bring_Back_Tab;

   procedure Open_Tab_Menu (Model : in out Files.Model.Window_Model; X, Y : Natural) is
   begin
      if not Files.Model.Other_Input_Owning_Overlay_Is_Open (Model, Except => Files.UI_Types.Context_Menu_Overlay) then
         Files.Model.Context_Menu.Open (Model, X, Y, Files.UI_Types.Context_Menu_Tab);
      end if;
   end Open_Tab_Menu;

   function Take_Tab_Request (Model : in out Files.Model.Window_Model) return Files.Model.Tabs.Request is
     (Files.Model.Tabs.Take_Request (Model));

   procedure Show_Tabs
     (Model  : in out Files.Model.Window_Model;
      Paths  : Files.Types.String_Vectors.Vector;
      Active : Positive;
      First  : Positive;
      Can_Reopen : Boolean) is
   begin
      Files.Model.Tabs.Set_Tabs (Model, Paths, Active, First, Can_Reopen);
   end Show_Tabs;

   procedure Set_Preview_Box (Model : in out Files.Model.Window_Model; Width : Natural; Height : Natural) is
   begin
      Files.Model.Quick_Look.Set_Box (Model, Width, Height);
   end Set_Preview_Box;

   procedure Set_Quick_Look_Metrics
     (Model      : in out Files.Model.Window_Model;
      Max_Scroll : Natural;
      Page_Rows  : Natural) is
   begin
      Files.Model.Quick_Look.Set_Text_Metrics (Model, Max_Scroll, Page_Rows);
   end Set_Quick_Look_Metrics;

   function Handle_Preview_Text
     (Model  : in out Files.Model.Window_Model;
      Spot   : Files.Quick_Look.Text_Spot;
      Unit   : Files.Quick_Look.Selection_Unit;
      Extend : Boolean)
      return Controller_Result
   is
      Top : Files.Model.Input_Overlay;
   begin
      if not Files.Model.Topmost_Overlay (Model, Top)
        or else Files.UI_Types."/=" (Top, Files.UI_Types.Quick_Look_Overlay)
        or else not Files.Model.Quick_Look.Is_Searchable (Model)
      then
         return Make_Result (Controller_Ignored);
      end if;
      if Extend then
         Files.Model.Quick_Look.Extend_Selection (Model, Spot);
      else
         Files.Model.Quick_Look.Press_Text (Model, Spot, Unit);
      end if;
      return Make_Result (Controller_Text_Updated);
   end Handle_Preview_Text;

   procedure Reveal_Preview_Match
     (Model      : in out Files.Model.Window_Model;
      Row        : Natural;
      Page_Rows  : Natural;
      Max_Scroll : Natural) is
   begin
      Files.Model.Quick_Look.Reveal_Match (Model, Row, Page_Rows, Max_Scroll);
   end Reveal_Preview_Match;

   procedure Expire_Type_Ahead (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Selection.Reset_Type_Ahead (Model);
   end Expire_Type_Ahead;

   procedure Expire_Launch_Notice (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Expire_Launch_Notice (Model);
   end Expire_Launch_Notice;

   procedure Note_System_Clipboard_Written (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Clipboard.Clear_System_Request (Model);
   end Note_System_Clipboard_Written;

   procedure Open_Reached_Server
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
   is
      Folder    : constant String := Files.Model.Network.Reached_Folder (Model);
      Operation : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Operation);
   begin
      Files.Model.Network.Clear_Connection (Model);
      Files.Model.Network.Mark_Known_Servers_Stale (Model);
      if Folder /= "" then
         --  A failure to list it is on the error line, as for any root.
         Operation := Files.Operations.Navigation.Select_Root (Model, Settings, Folder);
      end if;
   end Open_Reached_Server;

   procedure Show_Known_Servers
     (Model   : in out Files.Model.Window_Model;
      Servers : Files.Types.String_Vectors.Vector) is
   begin
      Files.Model.Network.Set_Known_Servers (Model, Servers);
   end Show_Known_Servers;

   procedure Open_Window (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Set_Can_Elevate (Model, Hostkit.Elevation.Available);
      Files.Model.Handover.Set_Host_Offers
        (Model,
         (Background => Hostkit.Desktop_Background.Is_Supported,
          Mail       => Hostkit.Sharing.Can_Mail,
          Bluetooth  => Hostkit.Sharing.Can_Send_By_Bluetooth,
          Map        => True));
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Model.Tree_Panel.Load_In_Background (Model);
   end Open_Window;

   procedure Yield_Settings_Pane (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Settings_Pane.Close (Model);
   end Yield_Settings_Pane;

   procedure Open_Settings_Window
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Path     : String) is
   begin
      Files.Model.Initialize (Model, Path, Files.Items.Item_Vectors.Empty_Vector, Path);
      Files.Model.Settings_Pane.Make_Window (Model);
      Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);
   end Open_Settings_Window;

   procedure Open_Preview_Window
     (Source   : in out Files.Model.Window_Model;
      Target   : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      Release_Jobs (Target);
      Files.Model.Quick_Look.Detach (Source, Target);
      Files.Operations.Apply_Ui_State (Target, Settings);
   end Open_Preview_Window;

   procedure Preview_Extracted_Text (Model : in out Files.Model.Window_Model) is
   begin
      if Files.Model.Item_Count (Model) > 0 then
         Files.Model.Selection.Select_Visible (Model, 1);
         Files.Model.Quick_Look.Open
           (Model,
            Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model), Whole => True));
      end if;
   end Preview_Extracted_Text;

   function Take_Extracted_Text (Model : in out Files.Model.Window_Model) return String is
     (Files.Model.Quick_Look.Take_Text_Work (Model));

   procedure Zoom_Preview
     (Model : in out Files.Model.Window_Model;
      Steps : Integer;
      Held  : Boolean := False;
      At_X  : Integer := 0;
      At_Y  : Integer := 0) is
   begin
      Files.Model.Quick_Look.Zoom_By (Model, Steps, Held, At_X, At_Y);
   end Zoom_Preview;

   procedure Set_Preview_Zoom
     (Model   : in out Files.Model.Window_Model;
      Percent : Positive;
      Snap    : Boolean := True) is
   begin
      Files.Model.Quick_Look.Zoom_To (Model, Percent, Snap);
   end Set_Preview_Zoom;

   procedure Set_Preview_Position
     (Model : in out Files.Model.Window_Model; Position : Natural; Settled : Boolean) is
   begin
      Files.Model.Playback.Move_To (Model, Position, Settled);
   end Set_Preview_Position;

   procedure Set_Preview_Volume
     (Model : in out Files.Model.Window_Model; Volume : Files.Sound_Types.Volume_Percent) is
   begin
      Files.Model.Playback.Set_Volume (Model, Volume);
   end Set_Preview_Volume;

   procedure Pan_Preview (Model : in out Files.Model.Window_Model; Right : Integer; Down : Integer) is
   begin
      Files.Model.Quick_Look.Pan (Model, Right, Down);
   end Pan_Preview;

   function End_Preview_Window (Model : in out Files.Model.Window_Model) return Boolean is
   begin
      if Files.Model.Quick_Look.Left_Origin (Model) then
         Files.Model.Quick_Look.Become_Browser (Model);
         return False;
      end if;
      return True;
   end End_Preview_Window;

   procedure Report_Unsafe_Transport (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Set_Error (Model, "error.recovery.unsafe_transport");
   end Report_Unsafe_Transport;

   function Handle_Text_Click
     (Model           : in out Files.Model.Window_Model;
      Target          : Files.UI_Types.Focus_Target;
      Cursor_Position : Natural;
      Item_Index      : Natural := 0;
      Extend          : Boolean := False;
      Word            : Boolean := False)
      return Controller_Result
 is separate;

   --  Drain the settings panel's emitted change into the draft. A toggle,
   --  choice, number or captured shortcut auto-saves (persist + refresh), as
   --  do reset, add and remove when the file would hold something new
   --  (Settings_Form.Apply); that needs the settings path
   --  (Complete_Settings_Command). Text edits are applied, and saved when
   --  Enter commits them (Commit_Focused_Text).
   function Applied_Settings_Change
     (Model : in out Files.Model.Window_Model)
      return Controller_Result is
   begin
      if Files.Overlays.Settings_Form.Apply_Change (Model, Files.Model.Settings_Pane.Take_Change (Model)) then
         return Make_Result (Controller_Needs_Settings_Path, Files.Commands.Save_Settings_Command);
      else
         return Make_Result (Controller_Text_Updated);
      end if;
   end Applied_Settings_Change;

   --  Consume a key while a settings Shortcut field is armed for capture: Escape
   --  cancels, an unmodified Backspace/Delete unbinds, any other representable
   --  chord is committed. The committed change flows through Applied_Settings_Change
   --  (which rebinds the live keymap and auto-saves).
   function Capture_Settings_Shortcut
     (Model     : in out Files.Model.Window_Model;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result is separate;

   --  Move the settings pane to the next/previous section tab, wrapping. This is
   --  the only keyboard path between sections -- Up/Down move field focus within
   --  the active section, never across tabs.
   procedure Cycle_Settings_Section (Model : in out Files.Model.Window_Model; Forward : Boolean) is
      Count  : constant Natural := Files.Model.Settings_Pane.Section_Count (Model);
      Active : constant Natural := Files.Model.Settings_Pane.Active_Section (Model);
   begin
      if Count <= 1 then
         return;
      elsif Forward then
         Files.Model.Settings_Pane.Set_Active_Section (Model, (if Active >= Count then 1 else Active + 1));
      else
         Files.Model.Settings_Pane.Set_Active_Section (Model, (if Active <= 1 then Count else Active - 1));
      end if;
   end Cycle_Settings_Section;

   function Handle_Settings_Click
     (Model : in out Files.Model.Window_Model;
      X     : Integer;
      Y     : Integer)
      return Controller_Result is
   begin
      if not Files.Model.Settings_Pane.Is_Open (Model)
        or else Files.Model.Other_Input_Owning_Overlay_Is_Open (Model, Except => Files.UI_Types.Settings_Pane_Overlay)
        or else not Files.Model.Settings_Pane.Click (Model, X, Y)
      then
         return Make_Result (Controller_Ignored);
      end if;
      return Applied_Settings_Change (Model);
   end Handle_Settings_Click;

   --  Whether a key pressed without modifiers (Enter, Space, Delete,
   --  Backspace) asks for a command that only lacks a selection. Such a key
   --  is easily meant for another window or pressed by mistake: it then does
   --  nothing, where a menu, the palette or a chord says what is missing.
   function Key_Wants_Selection
     (Id        : Files.Commands.Command_Id;
      Model     : Files.Model.Window_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use type Files.Command_Reasons.Disabled_Reason;
   begin
      return Modifiers = Guikit.Input.No_Modifiers
        and then Files.Commands.Status.Status_Of (Id, Model).Reason = Files.Command_Reasons.Selection_Empty_Reason;
   end Key_Wants_Selection;

   function Commit_Focused_Text
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result;

   --  Close the regexp helper and have the field it was opened from ask for
   --  its expression: a preview's search, or the filter, which starts the
   --  search where the query looks further.
   function Accept_Regexp
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result is separate;

   --  Follow what a key or a press changed in the regexp helper.
   function Followed_Regexp_Change
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result is
   begin
      case Files.Overlays.Regexp_Helper.Apply_Change (Model) is
         when Files.Regexp_Forms.Goes_On   =>
            null;
         when Files.Regexp_Forms.Cancelled =>
            Files.Model.Regexp_Helper.Close (Model);
         when Files.Regexp_Forms.Accepted  =>
            return Accept_Regexp (Model, Settings);
      end case;
      return Make_Result (Controller_Text_Updated);
   end Followed_Regexp_Change;

   function Handle_Regexp_Click
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      X        : Integer;
      Y        : Integer)
      return Controller_Result is
   begin
      if not Files.Model.Window_Overlay_Shown (Model, Files.UI_Types.Regexp_Helper_Overlay)
        or else not Files.Model.Regexp_Helper.Click (Model, X, Y)
      then
         return Make_Result (Controller_Ignored);
      end if;
      return Followed_Regexp_Change (Model, Settings);
   end Handle_Regexp_Click;

   function Commit_Focused_Text
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result
 is separate;

   function Root_Highlight_Result
     (Model      : in out Files.Model.Window_Model;
      Navigation : Files.Input_Actions.Grid_Navigation)
      return Controller_Result
   is
      Old_Index : constant Natural := Files.Model.Root_Selector.Selected_Index (Model);
   begin
      case Navigation.Move is
         when Files.Input_Actions.Grid_Step =>
            Files.Model.Root_Selector.Move_Selection (Model, Navigation.Direction);
         when Files.Input_Actions.Grid_First =>
            Files.Model.Root_Selector.Set_Selected_Index (Model, 1);
         when Files.Input_Actions.Grid_Last =>
            Files.Model.Root_Selector.Set_Selected_Index (Model, Files.Model.Root_Selector.Count (Model));
         --  The selector shows every root at once: there is no page to turn.
         when Files.Input_Actions.No_Grid_Move
            | Files.Input_Actions.Grid_Page_Up
            | Files.Input_Actions.Grid_Page_Down =>
            null;
      end case;
      return Changed_Result (Old_Index, Files.Model.Root_Selector.Selected_Index (Model), Controller_Selection_Moved);
   end Root_Highlight_Result;

   function Selection_Result
     (Model      : in out Files.Model.Window_Model;
      Navigation : Files.Input_Actions.Grid_Navigation)
      return Controller_Result
   is separate;

   function Handle_Key
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Key       : Guikit.Input.Key_Code;
      Action    : Files.Input_Actions.Input_Action;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Tree_Page_Rows : Natural := 0)
      return Controller_Result
 is separate;

end Files.Controller;
