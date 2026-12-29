--  The text selected in the focused single-line field: the path, the filter,
--  the owner or group, a preview's search, the palette's query and a text in
--  the settings pane. A rename's fields select together and are
--  Files.Model.Rename's.
package Files.Model.Field_Selection is

   --  Whether the focused field is one whose text these select.
   --
   --  @param Model Model to inspect.
   --  @return False with no such field focused.
   function Is_Offered (Model : Window_Model) return Boolean;

   --  What is selected in the focused text input, as byte offsets into
   --  Focused_Text.
   --
   --  @param Model Model to inspect.
   --  @param From Where the selected text begins; the caret when none is.
   --  @param To Just past its end; From when none is.
   procedure Selected_Range (Model : Window_Model; From, To : out Natural);

   --  The text selected in the focused field.
   --
   --  @param Model Model to inspect.
   --  @return The text, "" when none is selected.
   function Selected_Text (Model : Window_Model) return String;

   --  Select from where the selection began -- the caret, when there is
   --  none -- to Position, where the caret goes.
   --
   --  @param Model Model to update.
   --  @param Position Zero-based byte offset, clamped to the text.
   procedure Extend_To (Model : in out Window_Model; Position : Natural);

   --  Select the word at Position.
   --
   --  @param Model Model to update.
   --  @param Position Zero-based byte offset in the word.
   procedure Select_Word (Model : in out Window_Model; Position : Natural);

   --  Select the focused field's whole text.
   --
   --  @param Model Model to update.
   procedure Select_All (Model : in out Window_Model);

   --  Whether a point is on the text of the overlay's field that has the
   --  keyboard, the palette's query or a text in the settings pane, where the
   --  last frame drew it.
   --
   --  @param Model Model to inspect.
   --  @param X Horizontal window coordinate in pixels.
   --  @param Y Vertical window coordinate in pixels.
   --  @return False with no such field focused.
   function Overlay_Text_Hit (Model : Window_Model; X, Y : Integer) return Boolean;

   --  Where in that field's text a pointer at X puts the caret; past either
   --  end of the field, at that end.
   --
   --  @param Model Model to inspect.
   --  @param X Horizontal window coordinate in pixels.
   --  @return Zero-based byte offset into Focused_Text.
   function Overlay_Cursor_At (Model : Window_Model; X : Integer) return Natural;

   --  Leave nothing selected, the caret where it is.
   --
   --  @param Model Model to update.
   procedure Deselect_All (Model : in out Window_Model);

end Files.Model.Field_Selection;
