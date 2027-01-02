with Files.Folder_Differences;
with Files.Media_Facts;
with Files.Commands;
with Files.Desktop_Application_Types;
with Guikit.Command_Palette;
--  The command palette overlay: opening and closing it, its query and selection, the
--  Open With listing it can show instead of the commands, the command list
--  its guikit component holds (built, in the current language, outside the
--  model by Files.Overlays.Command_Palette, which hands it over through List) and the
--  command a chosen row names, and the visit through which the window layer
--  drives that component.
--  Guikit.Command_Palette owns the query, selection, scroll, filtering and
--  rendering.
package Files.Model.Command_Palette is

   --  Whether the palette holds the command list for the model as it is: one
   --  was handed over (List) since the model last changed. Opening the
   --  palette, and any change after, leaves it unlisted until then.
   --
   --  @param Model Model to inspect.
   --  @return True when the listed commands are current.
   function Is_Listed
     (Model : Window_Model)
      return Boolean;

   --  Hand the palette the commands it lists, in the current mode, unfiltered
   --  (Files.Overlays.Command_Palette.Commands): the query and the selection are kept,
   --  the selection clamped to the new results.
   --
   --  @param Model Model whose palette lists them; Is_Listed is True after.
   --  @param Commands Every visible registered command (Commands mode), each
   --    Id its Files.Commands enumeration position, or every listed
   --    application (Open-With mode), each Id its one-based index into
   --    Open_With_Applications.
   procedure List
     (Model    : in out Window_Model;
      Commands : Guikit.Command_Palette.Command_Vectors.Vector);

   --  The command of the palette's highlighted row: the inverse of the Id
   --  List gives each row in Commands mode. No_Command in Open-With mode,
   --  with nothing highlighted, or for an Id outside the enumeration (a stale
   --  or malformed palette model).
   --
   --  @param Model Current model, for the mode and the highlighted row.
   --  @return The highlighted command, or No_Command.
   function Selected_Command
     (Model : Window_Model)
      return Files.Commands.Command_Id;

   --  Leave the palette unlisted (Is_Listed), so it is listed again before
   --  its next use: what a row shows beyond this model -- a shortcut, which
   --  another window may have rebound -- changed.
   --
   --  @param Model Model whose palette is listed again.
   procedure Relist
     (Model : in out Window_Model);

   --  Open the command palette, with nothing listed yet (Is_Listed is
   --  False) until List hands it its commands.
   --
   --  @param Model Model to update.
   procedure Open
     (Model : in out Window_Model);

   --  Open the command palette as the "Open With" picker: Applications are
   --  listed (once List hands them over) for the user to choose the one that
   --  opens Targets. The list is stored once, here, so the list drawn and the
   --  one a choice is resolved against are the same however the installed
   --  set changes.
   --
   --  @param Model Model to update.
   --  @param Targets Full paths the chosen application should open.
   --  @param Applications Installed applications, in picker order.
   procedure Open_With
     (Model        : in out Window_Model;
      Targets      : Files.Types.String_Vectors.Vector;
      Applications : Files.Desktop_Application_Types.Application_Vectors.Vector);

   --  Close the command palette.
   --
   --  @param Model Model to update.
   procedure Close
     (Model : in out Window_Model);

   --  Toggle the command palette.
   --
   --  @param Model Model to update.
   procedure Toggle
     (Model : in out Window_Model);

   --  Return whether the command palette is open.
   --
   --  @param Model Model to inspect.
   --  @return True when command palette is open.
   function Is_Open
     (Model : Window_Model)
      return Boolean;

   --  Replace the palette's query text (resets its selection).
   --
   --  @param Model Model to update.
   --  @param Text New query text.
   procedure Set_Query (Model : in out Window_Model; Text : String);

   --  Put a text in the field for the user to keep or change: it is selected,
   --  so typing replaces it.
   --
   --  @param Model Model to update.
   --  @param Text The text offered.
   procedure Offer_Query (Model : in out Window_Model; Text : String);

   --  Move the highlighted result by Delta_Rows (clamped/wrapped by the palette).
   --
   --  @param Model Model to update.
   --  @param Delta_Rows Signed number of rows to move the selection.
   procedure Move_Selection (Model : in out Window_Model; Delta_Rows : Integer);

   --  Highlight the first result.
   --
   --  @param Model Model to update.
   procedure Select_First (Model : in out Window_Model);

   --  Highlight the last result.
   --
   --  @param Model Model to update.
   procedure Select_Last (Model : in out Window_Model);

   --  Move the selection by one page.
   --
   --  @param Model Model to update.
   --  @param Down True to page down, False to page up.
   procedure Page (Model : in out Window_Model; Down : Boolean);

   --  Offer the results' scrollbar a press: on its thumb it takes hold of it
   --  for Drag_Scrollbar, beside the thumb it turns a page.
   --
   --  @param Model Model to update.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @return Whether the press was on the bar.
   function Press_Scrollbar (Model : in out Window_Model; X, Y : Integer) return Boolean;

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param Model Model to update.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (Model : in out Window_Model; Y : Integer);

   --  Select the palette result at a window coordinate, using the last render.
   --
   --  @param Model Model to update.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return True when a result row was hit (and is now selected).
   function Click (Model : in out Window_Model; X : Integer; Y : Integer) return Boolean;

   --  The Id of the highlighted command, or 0 when none. In Palette_Commands
   --  mode this is Files.Commands.Command_Id'Pos of the command; in
   --  Palette_Open_With mode the one-based application index.
   --
   --  @param Model Model to inspect.
   --  @return The chosen command Id, or 0.
   function Selected_Id (Model : Window_Model) return Natural;

   --  Number of results matching the current query (from the last render's
   --  command list).
   --
   --  @param Model Model to inspect.
   --  @return The result count.
   function Result_Count (Model : Window_Model) return Natural;

   --  Return the active command-palette mode.
   --
   --  @param Model Model to inspect.
   --  @return Palette_Commands for the registered-command picker, or
   --  Palette_Open_With for the "Open With" application picker.
   function Mode_Of
     (Model : Window_Model)
      return Palette_Mode;

   --  Return the stored "Open With" target paths.
   --
   --  @param Model Model to inspect.
   --  @return Full paths captured for the "Open With" picker.
   function Open_With_Targets
     (Model : Window_Model)
      return Files.Types.String_Vectors.Vector;

   --  Return the applications the "Open With" picker lists.
   --
   --  @param Model Model to inspect.
   --  @return The list stored when the picker opened; empty otherwise. A
   --    picker Id is a one-based index into it.
   function Open_With_Applications
     (Model : Window_Model)
      return Files.Desktop_Application_Types.Application_Vectors.Vector;

   --  Focus the command-palette input without changing its existing query.
   --
   --  @param Model Model to update.
   procedure Focus_Input
     (Model : in out Window_Model);

   --  Refresh the command palette for this frame -- its line height and
   --  texts -- and hand it to Draw, which draws it: the model holds the
   --  palette's state (query, selection, scroll, the commands listed), the
   --  window layer lists (List) and renders.
   --
   --  @param Model Model whose palette to visit.
   --  @param Line_Height Row height in pixels.
   --  @param Title The palette's heading, in the current language.
   --  @param Empty_State What it shows when no command matches.
   --  @param Close_Label Its close button's accessible name, in the current
   --    language.
   --  @param Placeholder What its query field shows while empty.
   --  @param Draw Draws the palette.
   procedure With_Panel
     (Model       : in out Window_Model;
      Line_Height : Positive;
      Title       : String;
      Empty_State : String;
      Close_Label : String;
      Placeholder : String;
      Draw        : not null access procedure (Palette : in out Guikit.Command_Palette.Palette));

   --  Open the palette as a prompt, its rows built from what is typed
   --  (Files.Overlays.Command_Palette) and not filtered by it.
   --
   --  @param Model Model to update.
   --  @param Kind The prompt.
   procedure Open_Prompt (Model : in out Window_Model; Kind : Prompt_Kind);

   --  Open the prompt for a saved search's name, what is suggested typed in.
   --
   --  @param Model Model to update.
   --  @param Kind Prompt_Save_Search or Prompt_Rename_Search.
   --  @param Suggested What the field holds at first.
   --  @param Subject The search renamed; "" for one that is saved.
   --  @param Taken The names of the other saved searches.
   procedure Open_Search_Prompt
     (Model     : in out Window_Model;
      Kind      : Prompt_Kind;
      Suggested : String;
      Subject   : String;
      Taken     : Files.Types.String_Vectors.Vector)
     with Pre => Kind in Prompt_Save_Search | Prompt_Rename_Search;

   --  Open the prompt for a command of the user's own to run, or to forget.
   --
   --  @param Model Model to update.
   --  @param Kind Prompt_Run_Command or Prompt_Forget_Command.
   --  @param Known The commands there are.
   procedure Open_Own_Prompt
     (Model : in out Window_Model;
      Kind  : Prompt_Kind;
      Known : Files.Settings.Own_Command_Vectors.Vector)
     with Pre => Kind in Prompt_Run_Command | Prompt_Forget_Command;

   --  @param Model Model to inspect.
   --  @return The commands that prompt was opened with.
   function Own_Commands (Model : Window_Model) return Files.Settings.Own_Command_Vectors.Vector;

   --  Open the prompt for a note, the one there is typed in.
   --
   --  @param Model Model to update.
   --  @param Note The note there is, or "".
   procedure Open_Note_Prompt (Model : in out Window_Model; Note : String);

   --  Open the prompt for the password of Archives, its field hidden.
   --
   --  @param Model Model to update.
   --  @param Archives The archives to extract with it, that first which asked.
   --  @param Wrong Whether the one given before was not the right one.
   --  @param Entry_Name The one file or folder in it to extract, or "" for all.
   procedure Ask_Password
     (Model      : in out Window_Model;
      Archives   : Files.Items.Item_Vectors.Vector;
      Wrong      : Boolean;
      Entry_Name : String := "")
     with Pre => not Archives.Is_Empty;

   --  @param Model Model to inspect.
   --  @return The archives a password is asked for; empty for another prompt.
   function Protected_Archives (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return What the password's prompt extracts of its archive, as a path
   --    in it; "" for all.
   function Protected_Entry (Model : Window_Model) return String;

   --  Open the prompt for which file or folder of Archive to extract. Its
   --  names are to be read for it (Names_Wanted_Of, Set_Archive_Names).
   --
   --  @param Model Model to update.
   --  @param Archive The archive.
   procedure Ask_Archive_Entry (Model : in out Window_Model; Archive : Files.Items.Directory_Item);

   --  @param Model Model to inspect.
   --  @return The archive that prompt asks about, alone; empty for another.
   function Entry_Archive (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return The archive whose names the prompt waits for, or "".
   function Names_Wanted_Of (Model : Window_Model) return String;

   --  Give the prompt the names in its archive; nothing when none waits.
   --
   --  @param Model Model to update.
   --  @param Names The paths in it, a folder's with '/' at its end.
   --  @param Readable Whether they could be read.
   procedure Set_Archive_Names
     (Model    : in out Window_Model;
      Names    : Files.Types.String_Vectors.Vector;
      Readable : Boolean);

   --  Open the prompt for what to change of what Song says of itself. What it
   --  says is to be read for it (Names_Wanted_Of, Set_Archive_Names: a text
   --  for each Files.Media_Facts.Sound_Field, in their order).
   --
   --  @param Model Model to update.
   --  @param Song The music file.
   procedure Ask_Sound_Field (Model : in out Window_Model; Song : Files.Items.Directory_Item);

   --  @param Model Model to inspect.
   --  @return The music file a prompt asks about, alone; empty for another.
   function Song_Of (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @param Field One of a song's details.
   --  @return What the song says of it, as read; "" when nothing.
   function Song_Says (Model : Window_Model; Field : Files.Media_Facts.Sound_Field) return String;

   --  From that prompt on to the one for a detail's new text, which begins
   --  as the one it has.
   --
   --  @param Model Model to update.
   --  @param Field What is changed.
   procedure Ask_Sound_Value (Model : in out Window_Model; Field : Files.Media_Facts.Sound_Field);

   --  @param Model Model with that prompt open.
   --  @return What it changes.
   function Asked_Field (Model : Window_Model) return Files.Media_Facts.Sound_Field
     with Pre => Prompt_Of (Model) = Prompt_Sound_Value;

   --  Open the prompt for what to do with two folders once they are compared
   --  (Wants_Comparison, Set_Comparison).
   --
   --  @param Model Model to update.
   --  @param Left A folder.
   --  @param Right Another.
   procedure Ask_Sync (Model : in out Window_Model; Left, Right : String);

   --  @param Model Model to inspect.
   --  @return The left folder compared.
   function Left_Folder (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The right folder compared.
   function Right_Folder (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return Whether that prompt waits for how its folders differ.
   function Wants_Comparison (Model : Window_Model) return Boolean;

   --  Give it that; nothing when none waits.
   --
   --  @param Model Model to update.
   --  @param Found How they differ.
   procedure Set_Comparison (Model : in out Window_Model; Found : Files.Folder_Differences.Comparison);

   --  @param Model Model to inspect.
   --  @return How they differ, as far as it is known.
   function Comparison_Of (Model : Window_Model) return Files.Folder_Differences.Comparison;

   --  @param Model Model to inspect.
   --  @return Whether the names in the archive were read, and could not be.
   function Names_Are_Unreadable (Model : Window_Model) return Boolean;

   --  The names that hold what is typed, in any case: what the prompt lists.
   --
   --  @param Model Model to inspect.
   --  @param Limit The most to give.
   --  @return Them, in order.
   function Matching_Entries (Model : Window_Model; Limit : Positive) return Files.Types.String_Vectors.Vector;

   --  Open the prompt for which template a new file starts as.
   --
   --  @param Model Model to update.
   --  @param Templates The templates there are, in the order listed.
   --  @param Folder The folder they lie in; "" when the host has none.
   procedure Ask_Template
     (Model     : in out Window_Model;
      Templates : Files.Items.Item_Vectors.Vector;
      Folder    : String);

   --  @param Model Model to inspect.
   --  @return Where the templates lie, or "".
   function Templates_Folder (Model : Window_Model) return String;

   --  The templates whose names hold what is typed, in any case.
   --
   --  @param Model Model to inspect.
   --  @return Them, in order.
   function Matching_Templates (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  Keep the password typed for a new archive and ask for it once more.
   --
   --  @param Model Model to update.
   --  @param Password What was typed first.
   procedure Keep_First_Password (Model : in out Window_Model; Password : String);

   --  Ask for a new archive's password anew, as the two typed differed.
   --
   --  @param Model Model to update.
   procedure Ask_New_Password_Again (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return A new archive's password as first typed; "" while that is asked.
   function First_Password (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return Whether the two passwords typed last differed.
   function Passwords_Differed (Model : Window_Model) return Boolean;

   --  Open the prompt for which archive to add the selection to.
   --
   --  @param Model Model to update.
   --  @param Archives The archives there are, in the order listed.
   procedure Ask_Archive_To_Add_To (Model : in out Window_Model; Archives : Files.Items.Item_Vectors.Vector);

   --  The archives to add to whose names hold what is typed, in any case.
   --
   --  @param Model Model to inspect.
   --  @return Them, in order.
   function Matching_Archives (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return True when the password asked for was given wrong before.
   function Password_Was_Wrong (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The search a rename's prompt is about; "" for any other.
   function Prompt_Subject (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The name typed in a saved search's prompt, without the blanks
   --    around it.
   function Typed_Name (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return True when another saved search has the name typed.
   function Name_Is_Taken (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The prompt the palette asks; No_Prompt in another mode.
   function Prompt_Of (Model : Window_Model) return Prompt_Kind;

   --  The palette's current query text. Guikit.Command_Palette owns the query,
   --  selection and scroll; these only forward to it.
   --
   --  @param Model Model to inspect.
   --  @return The current query text.
   function Query (Model : Window_Model) return String;

end Files.Model.Command_Palette;
