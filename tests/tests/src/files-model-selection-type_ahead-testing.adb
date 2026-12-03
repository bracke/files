package body Files.Model.Selection.Type_Ahead.Testing is

   function Type_Ahead_Target
     (Names       : Files.Types.String_Vectors.Vector;
      Prefix      : String;
      Start_Index : Natural)
      return Natural renames Files.Model.Selection.Type_Ahead.Type_Ahead_Target;

end Files.Model.Selection.Type_Ahead.Testing;
