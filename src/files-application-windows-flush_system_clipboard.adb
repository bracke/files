separate (Files.Application.Windows)
procedure Flush_System_Clipboard (Runtime : in out Runtime_Window) is
begin
   if Runtime.Handle = null
     or else not Files.Model.Clipboard.System_Request_Pending (Runtime.Model)
   then
      return;
   end if;

   Glfw.Windows.Clipboard.Set
     (As_Window (Runtime.Handle), Files.Model.Clipboard.System_Request_Text (Runtime.Model));

   Files.Controller.Note_System_Clipboard_Written (Runtime.Model);
end Flush_System_Clipboard;
