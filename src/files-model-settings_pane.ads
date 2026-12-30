with Guikit.Settings_Panel;
--  The settings pane: its draft, and the guikit settings panel holding
--  its focus, scroll, sections and shortcut capture.
--
--  Guikit.Settings_Panel owns the focus, scroll, hit-testing and rendering;
--  the operations here forward input to it, and the caller drains the
--  emitted change with Take_Change to apply it; the localized fields and
--  the mapping of a change onto the draft are built outside the model
--  (by the settings form) and handed in. Shortcut fields capture by
--  press: arming a focused Shortcut row (by click, or Begin_Capture on a
--  keyboard activation) makes Is_Capturing true; the controller then routes
--  the next physical chord here instead of acting on it, formats it to text,
--  and commits it with Set_Captured_Shortcut (empty text unbinds) or cancels
--  with Cancel_Capture.
package Files.Model.Settings_Pane is

   --  Close the settings pane, handing back its focus. It opens only through
   --  Begin_Edit, with a draft of the settings and the panel's fields for it.
   --
   --  @param Model Model to update.
   procedure Close
     (Model : in out Window_Model);

   --  Make the window the settings' own: one that shows the settings pane
   --  over all of itself and closes when the pane does.
   --
   --  @param Model Model to update.
   procedure Make_Window (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True when the window is the settings' own (Make_Window).
   function Is_Window (Model : Window_Model) return Boolean;

   --  Return whether the settings pane is visible.
   --
   --  @param Model Model to inspect.
   --  @return True when the settings pane is open.
   function Is_Open
     (Model : Window_Model)
      return Boolean;

   --  Begin editing settings values in the settings pane. The model never
   --  builds the panel's (localized) fields itself: the caller hands them in,
   --  built from the normalized draft (Files.Settings.Drafts.Normalize_Draft).
   --  Closing the pane lets go of Saved.
   --
   --  @param Model Model to update.
   --  @param Draft Draft values to edit, normalized.
   --  @param Fields The panel's fields for Draft.
   --  @param Saved The settings as saved (Saved_Of).
   procedure Begin_Edit
     (Model  : in out Window_Model;
      Draft  : Files.Settings.Settings_Draft;
      Fields : Guikit.Settings_Panel.Field_Vectors.Vector;
      Saved  : Files.Settings.Settings_Model);

   --  Return the current settings draft.
   --
   --  @param Model Model to inspect.
   --  @return Editable settings draft.
   function Draft_Of
     (Model : Window_Model)
      return Files.Settings.Settings_Draft;

   --  The font the window is to draw with: the settings window shows the
   --  draft's font while it is open, so stepping through the fonts previews
   --  each before it is saved; every other window shows Saved.
   --
   --  @param Model Model to inspect.
   --  @param Saved The saved font setting.
   --  @return The font setting to draw with.
   function Shown_Font
     (Model : Window_Model;
      Saved : Ada.Strings.Unbounded.Unbounded_String)
      return Ada.Strings.Unbounded.Unbounded_String;

   --  Replace the active settings draft and the panel's fields for it, so
   --  the panel never holds another draft's values (a key typed straight
   --  after a change lands on the entry the draft now shows). The caller
   --  normalizes the draft and builds the fields (Files.Overlays.Settings_Form).
   --
   --  @param Model Model to update.
   --  @param Draft Draft values to store, normalized.
   --  @param Fields The panel's fields for Draft.
   procedure Set_Draft
     (Model  : in out Window_Model;
      Draft  : Files.Settings.Settings_Draft;
      Fields : Guikit.Settings_Panel.Field_Vectors.Vector);

   --  The settings as saved: what the pane opened on, or what was saved or
   --  changed since (Set_Saved). A change saves only when it would make the
   --  settings say something else.
   --
   --  @param Model Model to inspect.
   --  @return The saved settings.
   function Saved_Of
     (Model : Window_Model)
      return Files.Settings.Settings_Model;

   --  Record the settings as saved while the pane is open: after its save,
   --  and after a command or another window changed them.
   --
   --  @param Model Model to update.
   --  @param Saved The settings now saved.
   procedure Set_Saved
     (Model : in out Window_Model;
      Saved : Files.Settings.Settings_Model);

   --  Move keyboard focus over the panel's fields (sections are skipped).
   --
   --  @param Model Model to update.
   --  @param Delta_Rows Signed number of fields to move focus.
   procedure Move_Focus (Model : in out Window_Model; Delta_Rows : Integer);

   --  Advance/retreat the focused toggle or choice, or step a focused number.
   --
   --  @param Model Model to update.
   --  @param Forward True to advance, False to retreat.
   procedure Cycle_Choice (Model : in out Window_Model; Forward : Boolean);

   --  Press the focused button row's highlighted button, as a click on it
   --  does; Left and Right (Cycle_Choice) move between the row's buttons.
   --
   --  @param Model Model to update.
   procedure Press_Focused_Button (Model : in out Window_Model);

   --  Replace the whole value of the focused text field.
   --
   --  @param Model Model to update.
   --  @param Text New text value.
   procedure Set_Focused_Value (Model : in out Window_Model; Text : String);

   --  Whether a dropdown field's list is open, which has the pane's keys,
   --  typed text, wheel and clicks until it closes.
   --
   --  @param Model Model to query.
   --  @return True while one is.
   function List_Is_Open (Model : Window_Model) return Boolean;

   --  Close the open list without a choice.
   --
   --  @param Model Model to update.
   procedure Close_List (Model : in out Window_Model);

   --  Offer a key to the focused dropdown field: the keys that open its list,
   --  and those the open list takes.
   --
   --  @param Model Model to update.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return True when the dropdown took it; a choice leaves its change for
   --    Take_Change.
   function Handle_List_Key
     (Model     : in out Window_Model;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean;

   --  Text typed with a list open: highlight the next option beginning with it.
   --
   --  @param Model Model to update.
   --  @param Text What was typed.
   procedure Type_In_List (Model : in out Window_Model; Text : String);

   --  Scroll the panel content by whole rows (positive scrolls down), or the
   --  open list.
   --
   --  @param Model Model to update.
   --  @param Lines Rows to scroll.
   procedure Scroll (Model : in out Window_Model; Lines : Integer);

   --  How far the panel content is scrolled, or the open list.
   --
   --  @param Model Model to inspect.
   --  @return The scroll offset in rows; 0 at the top.
   function Scroll_Offset (Model : Window_Model) return Natural;

   --  Offer the pane's scrollbar a press: on its thumb it takes hold of it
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

   --  Hit-test a window coordinate, focusing/editing the field under it.
   --
   --  @param Model Model to update.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return True when a field was hit.
   function Click (Model : in out Window_Model; X : Integer; Y : Integer) return Boolean;

   --  The change emitted by the panel's most recent input (clears on read).
   --
   --  @param Model Model to update.
   --  @return The pending change.
   function Take_Change (Model : in out Window_Model) return Guikit.Settings_Panel.Change;

   --  The focused field's current value ("" when none).
   --
   --  @param Model Model to inspect.
   --  @return The focused field's value.
   function Focused_Value (Model : Window_Model) return String;

   --  The focused field's kind (Section when none), so keys that act only on
   --  some kinds -- Space flips a toggle but types into a text field -- can
   --  tell them apart.
   --
   --  @param Model Model to inspect.
   --  @return The focused field's kind.
   function Focused_Kind (Model : Window_Model) return Guikit.Settings_Panel.Field_Kind;

   --  The focused field's Key ("" when none).
   --
   --  @param Model Model to inspect.
   --  @return The focused field's Key.
   function Focused_Key (Model : Window_Model) return String;

   --  Show the Ordinal-th settings section (clamped to the available range),
   --  moving focus to its first field. Used to drive the tab switcher
   --  programmatically (keyboard tab navigation and tests).
   --
   --  @param Model Model to update.
   --  @param Ordinal One-based section ordinal.
   procedure Set_Active_Section (Model : in out Window_Model; Ordinal : Natural);

   --  The number of settings sections (tabs) in the current field list.
   --
   --  @param Model Model to inspect.
   --  @return Section count (0 before the panel has been laid out).
   function Section_Count (Model : Window_Model) return Natural;

   --  The one-based ordinal of the currently shown settings section.
   --
   --  @param Model Model to inspect.
   --  @return Active section ordinal.
   function Active_Section (Model : Window_Model) return Natural;

   --  Arm the focused field for capture when it is an enabled Shortcut field.
   --
   --  @param Model Model to update.
   procedure Begin_Capture (Model : in out Window_Model);

   --  Whether a Shortcut field is armed for capture.
   --
   --  @param Model Model to inspect.
   --  @return True while a chord is being captured.
   function Is_Capturing (Model : Window_Model) return Boolean;

   --  The command identifier of the armed Shortcut field ("" when none). The
   --  field Key is "shortcut.<identifier>"; this returns that whole Key.
   --
   --  @param Model Model to inspect.
   --  @return The armed field's Key, or "".
   function Capturing_Key (Model : Window_Model) return String;

   --  Commit a captured chord (empty Text unbinds) to the armed field, disarm,
   --  and emit the panel's Value_Changed.
   --
   --  @param Model Model to update.
   --  @param Text The formatted chord text, or "" to unbind.
   procedure Set_Captured_Shortcut (Model : in out Window_Model; Text : String);

   --  Configure the settings panel (Config, built by the window layer with its
   --  localized texts) and hand it to Draw, which draws it with the fields
   --  the pane holds (installed with each draft, Set_Draft and Begin_Edit):
   --  the model holds the panel's state, the window layer renders.
   --
   --  @param Model Model whose panel to visit.
   --  @param Config The panel's configuration this frame.
   --  @param Draw Draws the panel.
   procedure With_Panel
     (Model  : in out Window_Model;
      Config : Guikit.Settings_Panel.Configuration;
      Draw   : not null access procedure (Panel : in out Guikit.Settings_Panel.Panel));

   --  The glyphs of the panel's glyph buttons, where its last frame has them.
   --
   --  @param Model Window model.
   --  @return The glyphs (Guikit.Settings_Panel.Placed_Glyphs).
   function Placed_Glyphs (Model : Window_Model) return Guikit.Settings_Panel.Placed_Glyph_Vectors.Vector;

   --  Disarm capture without changing any field.
   --
   --  @param Model Model to update.
   procedure Cancel_Capture (Model : in out Window_Model);

end Files.Model.Settings_Pane;
