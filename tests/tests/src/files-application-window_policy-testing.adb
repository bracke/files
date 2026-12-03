package body Files.Application.Window_Policy.Testing is

   function Unmirrored_Node_X (X, Width, Frame_Width : Natural) return Natural renames
     Files.Application.Window_Policy.Unmirrored_Node_X;

   function Window_Wait
     (Now     : Ada.Real_Time.Time;
      Pending : Window_Pending;
      Limit   : Duration;
      Prompt  : Duration)
      return Duration renames Files.Application.Window_Policy.Window_Wait;

end Files.Application.Window_Policy.Testing;
