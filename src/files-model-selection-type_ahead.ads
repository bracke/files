with Ada.Strings.Unbounded;
with Files.Types;

--  Pure type-to-select (type-ahead) matching over a visible item projection.
package Files.Model.Selection.Type_Ahead is

   --  Type_Ahead_Target over names read in place: no list of the names is
   --  built, and a plain-ASCII name is compared without folding a copy of it.
   --
   --  @param Count Number of visible items.
   --  @param Name_At The name of the item at a one-based visible index; an
   --    empty name never matches.
   --  @param Prefix UTF-8 encoded prefix typed by the user.
   --  @param Start_Index One-based visible index to begin scanning from.
   --  @return One-based visible index of the first match, or zero when none
   --    match or Prefix is empty.
   function Type_Ahead_Target
     (Count       : Natural;
      Name_At     : not null access function (Position : Positive) return Ada.Strings.Unbounded.Unbounded_String;
      Prefix      : String;
      Start_Index : Natural)
      return Natural;

   --  What a run of typed text does to the type-ahead prefix. A run holding
   --  a control byte or DEL is not type-ahead input. Typing one letter over
   --  and over cycles through the items beginning with it: the prefix
   --  collapses to that one codepoint and the scan starts just after the
   --  current selection. Any other run refines the prefix in place, the scan
   --  starting at the current selection so an item that still matches stays.
   --
   --  @param Buffer The prefix typed so far.
   --  @param Text The run just typed.
   --  @param Current The selected visible index (zero when none).
   --  @param Accepted False when Text is not type-ahead input; the other
   --    outs are then meaningless.
   --  @param Prefix The prefix to match and keep.
   --  @param Start The visible index the scan starts from.
   procedure Extend_Prefix
     (Buffer   : String;
      Text     : String;
      Current  : Natural;
      Accepted : out Boolean;
      Prefix   : out Ada.Strings.Unbounded.Unbounded_String;
      Start    : out Natural);

private

   --  A run is only fed to type-ahead when every byte is a printable glyph.
   --  Control bytes below the space and the DEL byte never start a prefix.
   --
   --  @param Text Candidate input run.
   --  @return True when every byte is printable.
   function Is_Printable_Run (Text : String) return Boolean;

   --  Return True when Text is a single UTF-8 codepoint repeated one or more
   --  times (case-insensitively), e.g. "d", "DD", "www": the repeated-letter
   --  cycling gesture.
   --
   --  @param Text Candidate input run.
   --  @return True when Text is one repeated codepoint.
   function Is_Repeated_Single_Codepoint (Text : String) return Boolean;

   --  Return the first UTF-8 codepoint of Text as a byte string.
   --
   --  @param Text Source text.
   --  @return The leading codepoint's bytes, or "" when Text is empty.
   function First_Codepoint (Text : String) return String;

   --  Return the visible index of the first item whose name starts with Prefix.
   --
   --  The search begins at Start_Index (one-based, inclusive) and wraps around
   --  to the front of the projection, so every item is considered exactly once.
   --  A Start_Index of zero, or one past the last item, begins the scan at the
   --  first item. Matching is case-insensitive and UTF-8 aware.
   --
   --  @param Names Visible item names in display order.
   --  @param Prefix UTF-8 encoded prefix typed by the user.
   --  @param Start_Index One-based visible index to begin scanning from.
   --  @return One-based visible index of the first match, or zero when none
   --    match or Prefix is empty.
   function Type_Ahead_Target
     (Names       : Files.Types.String_Vectors.Vector;
      Prefix      : String;
      Start_Index : Natural)
      return Natural;

end Files.Model.Selection.Type_Ahead;
