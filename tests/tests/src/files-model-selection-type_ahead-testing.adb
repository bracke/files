package body Files.Model.Selection.Type_Ahead.Testing is

   function Type_Ahead_Target
     (Names       : Files.Types.String_Vectors.Vector;
      Prefix      : String;
      Start_Index : Natural)
      return Natural renames Files.Model.Selection.Type_Ahead.Type_Ahead_Target;


   function Is_Printable_Run (Text : String) return Boolean
     renames Files.Model.Selection.Type_Ahead.Is_Printable_Run;

   function Is_Repeated_Single_Codepoint (Text : String) return Boolean
     renames Files.Model.Selection.Type_Ahead.Is_Repeated_Single_Codepoint;

   function First_Codepoint (Text : String) return String
     renames Files.Model.Selection.Type_Ahead.First_Codepoint;

end Files.Model.Selection.Type_Ahead.Testing;
