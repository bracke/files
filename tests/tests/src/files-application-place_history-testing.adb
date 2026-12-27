package body Files.Application.Place_History.Testing is

   function Is_Kde (Desktops : String) return Boolean
     renames Files.Application.Place_History.Is_Kde;

   function Message (Folder : String) return Files.Types.String_Vectors.Vector
     renames Files.Application.Place_History.Message;

   function Forget_Message return Files.Types.String_Vectors.Vector
     renames Files.Application.Place_History.Forget_Message;

end Files.Application.Place_History.Testing;
