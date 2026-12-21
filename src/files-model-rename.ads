--  Inline rename: one editable field per renamed item, its carets and
--  edits, and the targets a commit renames.
package Files.Model.Rename is

   --  Return whether rename can start for the current selection.
   --
   --  @param Model Model to inspect.
   --  @return True when at least one non-temporary item is selected.
   function Is_Enabled
     (Model : Window_Model)
      return Boolean;

   --  Toggle synchronized multi-item rename mode.
   --
   --  When starting, one inline rename field is created per selected loaded
   --  item, each with its caret placed before the file extension.
   --
   --  @param Model Model to update.
   procedure Toggle
     (Model : in out Window_Model);

   --  Return whether rename mode is active.
   --
   --  @param Model Model to inspect.
   --  @return True when rename mode is active.
   function Is_Active
     (Model : Window_Model)
      return Boolean;

   --  Return the first rename field's text (a shim for single-field callers).
   --
   --  @param Model Model to inspect.
   --  @return First field's rename text, or an empty string.
   function Text
     (Model : Window_Model)
      return String;

   --  Set the first rename field's text (a shim for single-field callers).
   --
   --  @param Model Model to update.
   --  @param Text New rename text for the first field.
   procedure Set_Text
     (Model : in out Window_Model;
      Text  : String);

   --  @param Model Model to inspect.
   --  @return The names a rename of the selection would start from, in the
   --    order its targets come (Targets).
   function Selected_Names (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return Every loaded item's name.
   function Folder_Names (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  Set the rename fields' texts to Names, one per target in the order
   --  Targets gives them, each caret at its end.
   --
   --  @param Model Model to update.
   --  @param Names The new names; extra ones are ignored, missing ones
   --    leave a field as it is.
   procedure Set_Texts
     (Model : in out Window_Model;
      Names : Files.Types.String_Vectors.Vector);

   --  Insert Text at every rename field's caret, advancing each caret.
   --
   --  @param Model Model to update.
   --  @param Text UTF-8 text to insert.
   --  @return True when any field changed.
   function Insert_At_Carets
     (Model : in out Window_Model;
      Text  : String)
      return Boolean;

   --  Delete, at every rename field's caret, the character or word before
   --  it (Backward) or after it.
   --
   --  @param Model Model to update.
   --  @param Backward Delete before the caret; otherwise at it.
   --  @param By_Word A word rather than one character.
   --  @return True when any field changed (the revision moves only then).
   function Delete
     (Model    : in out Window_Model;
      Backward : Boolean;
      By_Word  : Boolean := False)
      return Boolean;

   --  Move every rename field's caret one character or word in Direction.
   --
   --  @param Model Model to update.
   --  @param Direction Left and right move the way they point on the screen (Guikit.Bidi.Caret_Step); up
   --  moves back and down forward in the text.
   --  @param By_Word To the next word boundary rather than the next character.
   --  @param Extend Whether the text from where the selection began (the
   --    caret, when nothing was selected) to the moved caret is selected, as
   --    Shift with the key asks. Otherwise nothing stays selected.
   --  @return True when any caret moved (the revision moves only then).
   function Move_All_Carets
     (Model     : in out Window_Model;
      Direction : Guikit.Input.Navigation_Direction;
      By_Word   : Boolean := False;
      Extend : Boolean := False)
      return Boolean;

   --  Move every rename field's caret to the start of its text.
   --
   --  @param Model Model to update.
   --  @param Extend Whether the text from where the selection began (the
   --    caret, when nothing was selected) to the moved caret is selected, as
   --    Shift with the key asks. Otherwise nothing stays selected.
   --  @return True when any caret moved.
   function Set_All_Carets_Home
     (Model : in out Window_Model;
      Extend : Boolean := False)
      return Boolean;

   --  Move every rename field's caret to the end of its text.
   --
   --  @param Model Model to update.
   --  @param Extend Whether the text from where the selection began (the
   --    caret, when nothing was selected) to the moved caret is selected, as
   --    Shift with the key asks. Otherwise nothing stays selected.
   --  @return True when any caret moved.
   function Set_All_Carets_End
     (Model : in out Window_Model;
      Extend : Boolean := False)
      return Boolean;

   --  Set the caret of the rename field shown at Visible_Index only.
   --
   --  @param Model Model to update.
   --  @param Visible_Index One-based visible row index of the clicked field.
   --  @param Position Byte offset of the new caret (clamped to a boundary).
   --  @param Extend Whether the text from where the selection began (the
   --    caret, when nothing was selected) to Position becomes the selection,
   --    as a drag of the pointer asks. Otherwise nothing stays selected.
   procedure Set_Caret
     (Model         : in out Window_Model;
      Visible_Index : Natural;
      Position      : Natural;
      Extend        : Boolean := False);

   --  Select the word at Position in the rename field shown at
   --  Visible_Index, the caret at the word's end: what a double click asks.
   --
   --  @param Model Model to update.
   --  @param Visible_Index One-based visible row index of the clicked field.
   --  @param Position Byte offset the click landed on.
   procedure Select_Word
     (Model         : in out Window_Model;
      Visible_Index : Natural;
      Position      : Natural);

   --  The text selected in a rename field: the first field's that has any.
   --
   --  @param Model Model to inspect.
   --  @return The selected text; empty when no field has text selected.
   function Selected_Text
     (Model : Window_Model)
      return String;

   --  Select the whole name in every rename field, the caret at its end.
   --
   --  @param Model Window model.
   --  @return Whether a rename is active with a field to select in.
   function Select_All
     (Model : in out Window_Model)
      return Boolean;

   --  End the selection in every rename field: the text and the caret stay.
   --
   --  @param Model Window model.
   --  @return Whether a rename is active with a field to deselect in.
   function Deselect_All
     (Model : in out Window_Model)
      return Boolean;

   --  Visit each active rename field, so a caller rendering every row can
   --  index them once instead of searching the fields per row (a rename of
   --  a whole large folder made that quadratic). Nothing is visited when no
   --  rename is active.
   --
   --  @param Model Model to inspect.
   --  @param Visit Called once per field with the four below.
   --  @param Item_Index The field's item index; Files.Model.Temporary_Item_Index
   --    for the pending create row.
   --  @param Value Its text.
   --  @param Cursor Its caret byte offset.
   --  @param Anchor The other end of its selected text; Cursor when nothing
   --    is selected.
   procedure For_Each_Field
     (Model : Window_Model;
      Visit : not null access procedure
        (Item_Index : Natural; Value : UString; Cursor : Natural; Anchor : Natural));

   type Rename_Target is record
      Item_Index    : Natural := 0;
      Old_Full_Path : UString;
      Old_Name      : UString;
      New_Name      : UString;
   end record;

   package Target_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Rename_Target);

   --  Return the commit targets for the active real-item rename fields.
   --
   --  @param Model Model to inspect.
   --  @return One target per real rename field (temporary fields excluded).
   function Targets
     (Model : Window_Model)
      return Target_Vectors.Vector;

end Files.Model.Rename;
