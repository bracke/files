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

end Files.Model.Selection.Type_Ahead.Testing;
