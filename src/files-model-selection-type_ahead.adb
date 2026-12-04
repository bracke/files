with Files.Text_Basics;
with Files.Text_Case;
with Guikit.Utf8.Editing;

package body Files.Model.Selection.Type_Ahead is

   use Ada.Strings.Unbounded;

   function Is_Printable_Run (Text : String) return Boolean is
   begin
      if Text = "" then
         return False;
      end if;

      for Char of Text loop
         if Character'Pos (Char) < Character'Pos (' ')
           or else Character'Pos (Char) = 16#7F#
         then
            return False;
         end if;
      end loop;

      return True;
   end Is_Printable_Run;

   function Is_Repeated_Single_Codepoint (Text : String) return Boolean is
      Lower : constant String := Files.Text_Case.Fold_Case (Text);
      First : Natural;
      Cursor : Natural := 0;
      Unit   : Natural;
   begin
      if Lower = "" then
         return False;
      end if;

      First := Guikit.Utf8.Editing.Next_Boundary (Lower, 0);
      declare
         Head : constant String := Lower (Lower'First .. Lower'First + First - 1);
      begin
         Cursor := First;
         while Cursor < Lower'Length loop
            Unit := Guikit.Utf8.Editing.Next_Boundary (Lower, Cursor) - Cursor;
            if Unit /= Head'Length
              or else Lower (Lower'First + Cursor .. Lower'First + Cursor + Unit - 1) /= Head
            then
               return False;
            end if;
            Cursor := Cursor + Unit;
         end loop;
      end;

      return True;
   end Is_Repeated_Single_Codepoint;

   function First_Codepoint (Text : String) return String is
      Unit : constant Natural := Guikit.Utf8.Editing.Next_Boundary (Text, 0);
   begin
      if Text = "" or else Unit = 0 then
         return "";
      end if;

      return Text (Text'First .. Text'First + Unit - 1);
   end First_Codepoint;

   procedure Extend_Prefix
     (Buffer   : String;
      Text     : String;
      Current  : Natural;
      Accepted : out Boolean;
      Prefix   : out Unbounded_String;
      Start    : out Natural)
   is
      Combined : constant String := Buffer & Text;
   begin
      Accepted := Is_Printable_Run (Text);
      Prefix := Null_Unbounded_String;
      Start := Current;
      if not Accepted then
         return;
      end if;
      if Is_Repeated_Single_Codepoint (Combined) then
         Prefix := To_Unbounded_String (First_Codepoint (Combined));
         Start := Current + 1;
      else
         Prefix := To_Unbounded_String (Combined);
      end if;
   end Extend_Prefix;

   --  Whether Name, case-folded as Files.Text_Case.Fold_Case folds it, starts
   --  with Folded_Prefix. A name whose bytes up to just past the prefix's
   --  length are ASCII folds there to their lower case, whatever follows
   --  (normalization composes a character only with a mark after it), so it
   --  is compared in place; any other name is folded whole.
   function Starts_With_Folded
     (Name          : Unbounded_String;
      Folded_Prefix : String)
      return Boolean
   is
      --  One ASCII letter lowered, any other byte kept (the bytes this is
      --  asked about are ASCII).
      Prefix_Length : constant Natural := Folded_Prefix'Length;
      Name_Length   : constant Natural := Length (Name);
      Checked       : constant Natural := Natural'Min (Name_Length, Prefix_Length + 1);
      Prefix_Ascii  : constant Boolean := (for all C of Folded_Prefix => Character'Pos (C) < 128);
   begin
      if Prefix_Ascii and then (for all I in 1 .. Checked => Character'Pos (Element (Name, I)) < 128) then
         return Name_Length >= Prefix_Length
           and then (for all I in 1 .. Prefix_Length =>
                       Files.Text_Case.To_Lower_Ascii (Element (Name, I))
                       = Folded_Prefix (Folded_Prefix'First + I - 1));
      end if;
      return Files.Text_Basics.Starts_With (Files.Text_Case.Fold_Case (To_String (Name)), Folded_Prefix);
   end Starts_With_Folded;

   function Type_Ahead_Target
     (Count       : Natural;
      Name_At     : not null access function (Position : Positive) return Unbounded_String;
      Prefix      : String;
      Start_Index : Natural)
      return Natural
   is
      --  Folded once, not once per candidate.
      Folded_Prefix : constant String := Files.Text_Case.Fold_Case (Prefix);
      Start : Natural;
   begin
      if Prefix = "" or else Folded_Prefix = "" or else Count = 0 then
         return 0;
      end if;

      --  Normalise the start into 1 .. Count so the wrap-around scan visits
      --  every item exactly once regardless of an out-of-range request (for
      --  example a cycling search that starts one past the final item).
      Start := (if Start_Index = 0 then 1 else ((Start_Index - 1) mod Count) + 1);

      for Offset in 0 .. Count - 1 loop
         declare
            Index : constant Positive := ((Start - 1 + Offset) mod Count) + 1;
         begin
            if Starts_With_Folded (Name_At (Index), Folded_Prefix) then
               return Index;
            end if;
         end;
      end loop;

      return 0;
   end Type_Ahead_Target;

   function Type_Ahead_Target
     (Names       : Files.Types.String_Vectors.Vector;
      Prefix      : String;
      Start_Index : Natural)
      return Natural
   is
      function Name_At (Position : Positive) return Unbounded_String is (Names (Position));
   begin
      return Type_Ahead_Target (Natural (Names.Length), Name_At'Access, Prefix, Start_Index);
   end Type_Ahead_Target;

end Files.Model.Selection.Type_Ahead;
