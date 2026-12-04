with Files.Operations.History;
with Files.Operations.Paste;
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
with Files.Model.Filtering;
with Files.File_System.Search;
with Files.Overlays.Settings_Form;
with Files.IO.Fs_Primitives;
with Files.Job_Drivers.Foreground;
with Files.Timing;
with Files.Items;
with Files.Commands.Status;
with Ada.Strings.Unbounded;

with Guikit.Settings_Panel;

with Files.Desktop_Applications;
with Files.Breadcrumbs;
with Files.Folder_Tree;
with Guikit.Bidi;
with Guikit.Utf8.Editing;
with Files.Overlays.Command_Palette;
with Files.Model.Command_Palette;
with Files.Model.Root_Selector;
with Files.Model.Settings_Pane;
with Files.Model.Tree_Panel;
with Files.Model.Pasting;
with Files.Model.Rename;
with Files.Model.Context_Menu;
with Files.Model.Label_Picker;
with Files.Settings.Open_Actions;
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
   is
      use type Files.Settings.Storage.Commit_Decision;
      Updated : constant Files.Settings.Settings_Model := (Settings with delta Font_Pixel_Size => Size);
   begin
      Accepted := False;
      if Size = Settings.Font_Pixel_Size then
         return;
      end if;
      if Save_Now then
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      else
         Accepted := Apply_Unsaved (Model, Settings, Updated) = Files.Settings.Storage.Commit_Accepted;
         if Accepted then
            --  Written once the wheel or the held keys rest, as a held
            --  settings step is (Persist_Held_Settings).
            Files.Model.Defer_Held_Save (Model);
         end if;
      end if;
   end Set_Font_Size;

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
   is
      use type Files.Preference_Types.View_Mode;
      use type Files.Types.Sort_Field;

      Now     : constant UI_State := UI_State_Of (Model);
      Updated : Files.Settings.Settings_Model := Settings;
   begin
      Accepted := False;
      if Now.View /= Before.View then
         Updated.Default_View := Now.View;
      end if;
      if Now.Sort /= Before.Sort or else Now.Ascending /= Before.Ascending then
         Updated.Sort_Field_Value := Now.Sort;
         Updated.Sort_Ascending := Now.Ascending;
      end if;
      if Now.Info /= Before.Info then
         Updated.Info_Pane_Open := Now.Info;
      end if;
      if not Files.Settings.Same_Content (Updated, Settings) then
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      end if;
   end Persist_UI_State;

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
         null;
      end;
   end Advance_Foreground_Job;

   procedure Cancel_Folder_Scan (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Folder_Sizes.Update_Scan (Model, Files.Folder_Size.Measuring.Abandon'Access);
   end Cancel_Folder_Scan;

   procedure Release_Jobs (Model : in out Files.Model.Window_Model) is
      use type Files.Model.Foreground_Job_Kind;
   begin
      Cancel_Folder_Scan (Model);
      if Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
         --  Asked to stop as the user's Cancel asks, not just dropped: a
         --  helper keeps its grace to put back an original it was replacing
         --  (Files.Jobs.Process), and what the paste did so far -- the
         --  originals it preserved among it -- reaches the history, which
         --  sends those to the system trash as the window ends. Dropped, the
         --  helper was killed mid-replace and the originals stayed in hidden
         --  stages.
         Files.Job_Drivers.Foreground.Cancel (Model);
         if Files.Model.Jobs.Foreground_Job (Model) = Files.Model.Paste_Job then
            begin
               Files.Operations.Paste.Record_Paste_So_Far (Model);
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Controller");
            end;
         end if;
      end if;
      Files.Model.Jobs.End_Foreground_Job (Model);
      Files.Refresh.Cancel (Model);
   end Release_Jobs;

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
   is
      Held    : Boolean;
      Sized   : constant Boolean :=
        Width > 0 and then Height > 0
        and then (Settings.Window_Width /= Width or else Settings.Window_Height /= Height);
      Saved   : Commit_Outcome;
      Updated : Files.Settings.Settings_Model :=
        (if Sized then (Settings with delta Window_Width => Width, Window_Height => Height) else Settings);
      Moved   : Boolean;
   begin
      Finish_Stopped_Operation (Model, Settings);
      Release_Jobs (Model);
      Files.Operations.History.Release_History (Model);
      --  A drag cut short is owed its write as a held step is.
      Held := Files.Model.Take_Held_Save (Model) or else Dragged;
      --  What the jobs moved, renamed or removed before they stopped -- a
      --  paste's items so far, an operation helper's -- is followed in the
      --  same write: no later step of this window would follow it.
      declare
         Moves : constant Files.Types.Path_Move_Vectors.Vector := Files.Model.Recent.Take_Path_Moves (Model);
      begin
         Moved := With_Moves (Updated, Moves);
         --  One write, following nothing: the size and the moves (with what
         --  a held key or a drag put in force), or the held settings alone
         --  when nothing else changed or the write was refused.
         if Sized or else Moved then
            Saved := Commit (Model, Settings, Updated, Settings_Path, Own => Follow_None, Taken_In => Follow_None);
            if not Saved.Accepted and then Moved then
               Forget_Refused_Moves
                 (Model, Settings, Settings_Path, Moves, Own => Follow_None, Taken_In => Follow_None);
            end if;
         end if;
      end;
      if Held and then not Saved.Accepted then
         Saved.Saved := Persisted (Model, Settings, Settings_Path, Taken_In => Follow_None);
      end if;
   end End_Window;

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
   is
      Taken   : constant Files.Types.Path_Move_Vectors.Vector := Files.Model.Recent.Take_Path_Moves (Model);
      Moved   : Files.Settings.Settings_Model := Settings;
      Moves   : constant Boolean := With_Moves (Moved, Taken);
      Opened  : constant Files.Types.String_Vectors.Vector := Files.Model.Recent.Take_Recent_Opens (Model);
      Updated : Files.Settings.Settings_Model := Moved;
   begin
      Accepted := False;
      for Path of Opened loop
         Files.Settings.Path_References.Note_Recent (Updated, To_String (Path));
      end loop;
      if not Moves and then Opened.Is_Empty then
         return;
      end if;
      --  One edit, one write. Should the longer recent list make the file
      --  too big to load again, the moves still go in on their own: a
      --  refused recent list must not keep labels on paths that are gone.
      --  Should the moves themselves not fit, the paths they left are
      --  forgotten instead.
      Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      if not Accepted and then Moves and then not Opened.Is_Empty then
         Commit_Settings (Model, Settings, Moved, Settings_Path, Accepted => Accepted);
      end if;
      if not Accepted and then Moves then
         Forget_Refused_Moves (Model, Settings, Settings_Path, Taken);
      end if;
   end Note_Recent_Opens;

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
      else
         Files.Model.Cancel_Focus_Or_Edit (Model);
      end if;
      return Successful_Command_Result (Files.Commands.Close_Overlay_Command);
   end Close_Top_Or_Cancel;

   function Confirm_Tree_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      Mode : constant Files.Model.Tree_Pick_Mode := Files.Model.Tree_Panel.Pick_Mode_Of (Model);
   begin
      --  An empty target can occur while a newly seeded tree has no visible
      --  rows: the picker stays open rather than turning Choose into Cancel.
      if not Files.Model.Tree_Panel.Pick_Is_Active (Model)
        or else Mode = Files.Model.Pick_None
        or else Files.Model.Tree_Panel.Pick_Target (Model) = ""
      then
         return Make_Result (Controller_Ignored);
      end if;
      declare
         Command : constant Files.Commands.Command_Id :=
           (if Mode = Files.Model.Pick_Move then Files.Commands.Move_To_Command else Files.Commands.Copy_To_Command);
         Op      : constant Files.Operation_Results.Operation_Result :=
           Files.Operations.Paste.Begin_Paste_To
             (Model, Settings, Files.Model.Tree_Panel.Pick_Sources (Model),
              Files.Model.Tree_Panel.Pick_Target (Model),
              (if Mode = Files.Model.Pick_Move
                then Files.File_System_Types.Drop_Move
                else Files.File_System_Types.Drop_Copy));
      begin
         if Op.Status /= Files.Operation_Results.Operation_Success then
            return Make_Result (Controller_Ignored, Command, Op);
         end if;
         Files.Model.Tree_Panel.End_Pick (Model);
         return Make_Result (Controller_Command_Executed, Command, Op);
      end;
   end Confirm_Tree_Pick;

   --  Open root Root_Index of the root selector: what a click on it and the
   --  open-selected command both do. The command may come from the palette,
   --  open over the selector, so the overlay checks are the caller's.
   function Open_Root
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Positive)
      return Controller_Result;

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
      Text  : String) is
   begin
      case Files.Model.Focus (Model) is
         when Files.UI_Types.Focus_Path_Input =>
            Files.Model.Set_Path_Input_Text (Model, Text);
         when Files.UI_Types.Focus_Filter_Input =>
            Files.Model.Filtering.Set_Filter (Model, Text);
         when Files.UI_Types.Focus_Rename_Input =>
            Files.Model.Rename.Set_Text (Model, Text);
         when Files.UI_Types.Focus_Command_Palette =>
            Files.Model.Command_Palette.Set_Query (Model, Text);
            --  The query's matches are there before the next frame: a key
            --  queued behind the typing (Enter) acts on them.
            Files.Overlays.Command_Palette.Ensure_Listed (Model);
         when Files.UI_Types.Focus_Settings_Input =>
            Files.Model.Settings_Pane.Set_Focused_Value (Model, Text);
            declare
               Saved : constant Boolean :=
                 Files.Overlays.Settings_Form.Apply_Change (Model, Files.Model.Settings_Pane.Take_Change (Model));
               pragma Unreferenced (Saved);
            begin
               null;  --  a text edit updates the draft; Enter saves it (Commit_Focused_Text)
            end;
         when Files.UI_Types.Focus_Ownership_Input =>
            Files.Model.Ownership_Input.Set_Ownership_Input_Text (Model, Text);
         when Files.UI_Types.Focus_None =>
            null;
      end case;
   end Replace_Focused_Text;

   function Append_Focused_Text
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

   function Handle_Search_Scope_Toggle
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
 is separate;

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
      return Controller_Result is
   begin
      if not Files.Model.Pasting.Conflict_Is_Active (Model) then
         return Make_Result (Controller_Ignored);
      end if;
      return Make_Result
        (Controller_Command_Executed,
         Operation =>
           Files.Operations.Paste.Resolve_Paste_Conflict
             (Model     => Model,
              Settings  => Settings,
              Choice    => Choice,
              Apply_All => Files.Model.Pasting.Conflict_Apply_All (Model)));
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
   is
      Items : constant Files.Items.Item_Vectors.Vector :=
        Files.Model.Selection.Selected_Items (Model, Limit => 2);
   begin
      if Natural (Items.Length) /= 1 then
         return Make_Result (Controller_Ignored, Files.Commands.Open_Containing_Folder_Command);
      end if;

      declare
         Path   : constant String := To_String (Items.First_Element.Full_Path);
         Parent : constant String := Files.IO.Fs_Primitives.Parent_Directory (Path);
      begin
         if Parent = ""
           or else (Parent = Files.Model.Current_Path (Model)
                    and then not Files.Model.Filtering.Search_Results_Are_Active (Model)
                    and then not Files.Model.Recent.In_Recent_View (Model))
         then
            --  Already listing the containing folder (or no parent): nothing
            --  to do. Search results rooted there, or the Recent view, are
            --  not that listing: the folder is opened with the item selected.
            return Make_Result (Controller_Command_Executed, Files.Commands.Open_Containing_Folder_Command);
         end if;
         return Make_Result
           (Controller_Command_Executed,
            Files.Commands.Open_Containing_Folder_Command,
            Files.Operations.Navigation.Navigate_And_Select (Model, Settings, Path));
      end;
   end Reveal_Selected_Item;

   function Open_Root
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Positive)
      return Controller_Result is
   begin
      Files.Model.Root_Selector.Set_Selected_Index (Model, Root_Index);
      declare
         Path : constant String := Files.Model.Root_Selector.Path (Model, Root_Index);
         Kind : constant Files.File_System_Types.Root_Kind :=
           Files.Model.Root_Selector.Kind (Model, Root_Index);
      begin
         --  A favorite may target a file or a stale path; ordinary roots are
         --  always directories and take the direct navigation path.
         if Kind = Files.File_System_Types.Root_Favorite then
            case Files.Operations.Tree.Classify_Favorite (Path) is
               when Files.Operations.Tree.Favorite_Stale =>
                  --  Broken favorite: skip the click without raising so a stale
                  --  entry can never crash the selector.
                  return Make_Result (Controller_Ignored);
               when Files.Operations.Tree.Favorite_File =>
                  --  The folder opens with the file selected.
                  declare
                     Operation : constant Files.Operation_Results.Operation_Result :=
                       Files.Operations.Navigation.Navigate_And_Select (Model, Settings, Path);
                  begin
                     return Make_Result
                       ((if Operation.Status = Files.Operation_Results.Operation_Disabled
                         then Controller_Ignored
                         else Controller_Command_Executed),
                        Files.Commands.Open_Selected_Root_Command,
                        Operation);
                  end;
               when Files.Operations.Tree.Favorite_Folder =>
                  null;
            end case;
         end if;

         declare
            Operation : constant Files.Operation_Results.Operation_Result :=
              Files.Operations.Navigation.Select_Root (Model, Settings, Path);
         begin
            return Make_Result (Controller_Command_Executed, Files.Commands.Open_Selected_Root_Command, Operation);
         end;
      end;
   end Open_Root;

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
   is
      Segments : constant Files.Breadcrumbs.Segment_Vectors.Vector :=
        Files.Breadcrumbs.Segments (Files.Model.Current_Path (Model));
   begin
      if Files.Model.Input_Owning_Overlay_Is_Open (Model)
        or else Segment_Index = 0
        or else Segment_Index > Natural (Segments.Length)
      then
         return Make_Result (Controller_Ignored);
      end if;

      declare
         Target : constant String :=
           To_String (Segments.Element (Positive (Segment_Index)).Ancestor_Path);
      begin
         if Target = "" then
            return Make_Result (Controller_Ignored);
         end if;

         declare
            Operation : constant Files.Operation_Results.Operation_Result :=
              Files.Operations.Navigation.Select_Root (Model, Settings, Target);
         begin
            return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Operation);
         end;
      end;
   end Handle_Breadcrumb_Click;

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
      if not Tree_Node_Accepts_Click (Model, Node_Index) then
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

   --  Act on the palette's highlighted command (from Command_Palette.Selected_Id):
   --  launch the application in Open-With mode, otherwise execute the command,
   --  closing the palette on success (except Open_With, which re-opens the
   --  palette in application-picker mode).
   function Activate_Palette_Command
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      return Controller_Result
   is
      Id : Natural;
   begin
      --  Enter may come before the first frame since the palette opened.
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Id := Files.Model.Command_Palette.Selected_Id (Model);
      if Files.Model.Command_Palette.Mode_Of (Model) = Files.Model.Palette_Open_With then
         declare
            Apps : constant Files.Desktop_Applications.Application_Vectors.Vector :=
              Files.Model.Command_Palette.Open_With_Applications (Model);
         begin
            if Id in 1 .. Natural (Apps.Length) then
               return Launch_Application_Result (Model, Apps.Element (Id));
            end if;
            return Make_Result (Controller_Ignored);
         end;
      end if;

      declare
         Command : constant Files.Commands.Command_Id := Files.Model.Command_Palette.Selected_Command (Model);
         Result  : Controller_Result;
      begin
         if Command = Files.Commands.No_Command then
            return Make_Result (Controller_Ignored);
         end if;
         Result := Execute_Non_Settings_Command (Command, Model, Settings, Modifiers);
         if Result.Status /= Controller_Ignored
           and then Command /= Files.Commands.Open_With_Command
         then
            Files.Model.Command_Palette.Close (Model);
         end if;
         return Result;
      end;
   end Activate_Palette_Command;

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
      Modifiers    : Guikit.Input.Modifier_Set)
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
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Command_Palette => 0);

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
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Command_Palette => null;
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
         when Files.Input_Actions.No_Scroll_Target
            | Files.Input_Actions.Scroll_Settings_Pane
            | Files.Input_Actions.Scroll_Command_Palette => null;
      end case;
   end Scroll_To;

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

   procedure Expire_Type_Ahead (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Selection.Reset_Type_Ahead (Model);
   end Expire_Type_Ahead;

   procedure Note_System_Clipboard_Written (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Clipboard.Clear_System_Request (Model);
   end Note_System_Clipboard_Written;

   procedure Open_Window (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Model.Tree_Panel.Load_In_Background (Model);
   end Open_Window;

   procedure Report_Unsafe_Transport (Model : in out Files.Model.Window_Model) is
   begin
      Files.Model.Set_Error (Model, "error.recovery.unsafe_transport");
   end Report_Unsafe_Transport;

   function Handle_Text_Click
     (Model           : in out Files.Model.Window_Model;
      Target          : Files.UI_Types.Focus_Target;
      Cursor_Position : Natural;
      Item_Index      : Natural := 0)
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
   is
      Old_Index : constant Natural := Files.Model.Selection.Selected_Index (Model);
   begin
      case Navigation.Move is
         when Files.Input_Actions.Grid_Step =>
            Files.Model.Selection.Move (Model, Navigation.Direction);
         when Files.Input_Actions.Grid_First =>
            Files.Model.Selection.Select_First_Visible (Model);
         when Files.Input_Actions.Grid_Last =>
            Files.Model.Selection.Select_Last_Visible (Model);
         when Files.Input_Actions.Grid_Page_Up | Files.Input_Actions.Grid_Page_Down =>
            Files.Model.Selection.Move_By_Page
              (Model, Files.Model.Selection.Page_Rows (Model),
               Down => Navigation.Move = Files.Input_Actions.Grid_Page_Down);
         when Files.Input_Actions.No_Grid_Move =>
            null;
      end case;
      return Changed_Result (Old_Index, Files.Model.Selection.Selected_Index (Model), Controller_Selection_Moved);
   end Selection_Result;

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
