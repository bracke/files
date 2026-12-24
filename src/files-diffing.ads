with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Difflib;
with Guikit.Diff_View;

--  Two text files compared line by line and merged change by change: what
--  the diff window (Files.Diff_Window) shows and edits. The changes are
--  found by the difflib crate (git's own line diff); a change is copied
--  whole from one side to the other, which can be undone, and a side that
--  was changed is saved over its file.
package Files.Diffing is

   type Side is (Left_Side, Right_Side);

   --  The argument that asks this program for the diff window, followed by
   --  the two files' paths (Files.Application.Diff_Window).
   Window_Option : constant String := "--diff";

   --  Open a diff window for two files: this program again, as a process
   --  of its own, so the window stays beside the file browser's.
   --
   --  @param Left The left file's path.
   --  @param Right The right file's path.
   --  @return Whether the process was started.
   function Start_Window (Left : String; Right : String) return Boolean;

   --  Whether a file can be compared: read as text, not there or not
   --  readable, larger than Max_Bytes, or not text (it holds a NUL).
   type Read_Status is (Read_As_Text, Unreadable, Too_Large, Not_Text);

   --  The largest file read: a comparison holds both texts in memory.
   Max_Bytes : constant := 16 * 1024 * 1024;

   --  @param Path A file's path.
   --  @param Text Receives the file's bytes when it is read as text.
   --  @return Whether it was read.
   function Read
     (Path : String;
      Text : out Ada.Strings.Unbounded.Unbounded_String)
      return Read_Status;

   --  What tells whether the file at Path (a link's target) was written to
   --  since: its size, mode, owner and time of last change.
   --
   --  @param Path A file's path.
   --  @return Its revision; "" when it is gone or cannot be looked at.
   function Revision_Of (Path : String) return String;

   --  Write Text over the file at Path: to a temporary file beside it
   --  first, which then replaces it, so a failed write leaves the file as
   --  it was. The file keeps its mode, owner, access list and attributes,
   --  and a link stays one: its target is written. Where the host will not
   --  give another file the same owner, the file is written in place.
   --
   --  @param Path The file to replace.
   --  @param Text Its new content.
   --  @return True when the file now holds Text.
   function Save (Path : String; Text : String) return Boolean;

   type Side_Lines is array (Side) of Difflib.Line_Vectors.Vector;
   type Side_Flags is array (Side) of Boolean;

   --  The two texts as they were before a copy, to return to.
   type Earlier is record
      Lines    : Side_Lines;
      Modified : Side_Flags := [others => False];
   end record;

   package Earlier_Vectors is new Ada.Containers.Vectors (Positive, Earlier);

   --  The two texts' lines (each with its line end kept), the changes
   --  between them, the rows a diff view draws them in, which side differs
   --  from its file, and what Undo returns to. Read freely; changed only
   --  through the operations below.
   type Document is record
      Lines    : Side_Lines;
      Changes  : Guikit.Diff_View.Change_Vectors.Vector;
      Rows     : Guikit.Diff_View.Row_Vectors.Vector;
      Modified : Side_Flags := [others => False];
      History  : Earlier_Vectors.Vector;
      --  Lines that differ only in their whitespace count as equal.
      Ignore_Whitespace : Boolean := True;
   end record;

   --  Compare the texts again, with or without their whitespace.
   --
   --  @param Doc The comparison.
   --  @param Ignore True for lines differing only in whitespace to count
   --    as equal.
   procedure Set_Ignore_Whitespace (Doc : in out Document; Ignore : Boolean);

   --  @param Doc The comparison.
   --  @return Whether the two texts are the same, whitespace and all.
   function Same_Text (Doc : Document) return Boolean;

   --  Compare two texts afresh: nothing modified, nothing to undo.
   --
   --  @param Doc Receives the comparison.
   --  @param Left The left text.
   --  @param Right The right text.
   procedure Set_Texts
     (Doc   : out Document;
      Left  : String;
      Right : String);

   --  @param Doc A comparison.
   --  @param Which A side.
   --  @param Index A line number, from 1.
   --  @return That line with its line end; "" past the last line.
   function Line
     (Doc   : Document;
      Which : Side;
      Index : Positive)
      return String;

   --  @param Doc A comparison.
   --  @param Which A side.
   --  @return The side's whole text.
   function Text_Of (Doc : Document; Which : Side) return String;

   --  Copy a change to a side: that side's lines of the change become the
   --  other side's, and the two are compared again, so the change is gone
   --  and the later ones are renumbered. The side is then modified.
   --
   --  @param Doc The comparison to change.
   --  @param Change Which change, 1 .. Doc.Changes.Length; others do nothing.
   --  @param To The side that receives the other side's lines.
   procedure Copy_Change
     (Doc    : in out Document;
      Change : Positive;
      To     : Side);

   --  Take back the last copy not yet taken back.
   --
   --  @param Doc The comparison to change.
   --  @return False when there was nothing to take back.
   function Undo (Doc : in out Document) return Boolean;

   --  Note that a side now equals its file (it was saved).
   --
   --  @param Doc The comparison.
   --  @param Which The side saved.
   procedure Mark_Saved (Doc : in out Document; Which : Side);

   --  The change to go to from a row: the first one starting after it, or
   --  the last one starting before it.
   --
   --  @param Doc A comparison.
   --  @param Current The change the view is at; 0 for none.
   --  @param Forward Towards the end (True) or the start.
   --  @return The change to go to; Current when there is none further.
   function Neighbour
     (Doc     : Document;
      Current : Natural;
      Forward : Boolean)
      return Natural;

private

   --  Write Text as the whole of a file, into the file itself (which keeps
   --  its owner, mode and links), made when it is not there. Raises what
   --  the host refuses.
   --
   --  @param Target The file, no link.
   --  @param Text What it is to hold.
   procedure Write_In_Place (Target : String; Text : String);

end Files.Diffing;
