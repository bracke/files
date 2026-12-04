with Files.Types;

--  Test-only access to Files.Model.Selection.Type_Ahead's private part.
package Files.Model.Selection.Type_Ahead.Testing is

   --  Return the visible index of the first item whose name starts with
   --  Prefix, over a list of the names
   --  (Files.Model.Selection.Type_Ahead.Type_Ahead_Target).
   --
   --  @param Names Visible item names in display order.
   --  @param Prefix UTF-8 encoded prefix typed by the user.
   --  @param Start_Index One-based visible index to begin scanning from.
   --  @return One-based visible index of the first match, or zero.
   function Type_Ahead_Target
     (Names       : Files.Types.String_Vectors.Vector;
      Prefix      : String;
      Start_Index : Natural)
      return Natural;

   --  @param Text Candidate input run.
   --  @return True when every byte is printable
   --    (Files.Model.Selection.Type_Ahead.Is_Printable_Run).
   function Is_Printable_Run (Text : String) return Boolean;

   --  @param Text Candidate input run.
   --  @return True when Text is one codepoint repeated, case-insensitively
   --    (Files.Model.Selection.Type_Ahead.Is_Repeated_Single_Codepoint).
   function Is_Repeated_Single_Codepoint (Text : String) return Boolean;

   --  @param Text Source text.
   --  @return Text's leading codepoint's bytes
   --    (Files.Model.Selection.Type_Ahead.First_Codepoint).
   function First_Codepoint (Text : String) return String;

end Files.Model.Selection.Type_Ahead.Testing;
