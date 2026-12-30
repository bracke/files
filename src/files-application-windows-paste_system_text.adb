separate (Files.Application.Windows)
procedure Paste_System_Text (Runtime : in out Runtime_Window) is
   Result : Files.Interaction.Interaction_Result;
begin
   --  What a key before this one in the same step copied goes there first.
   Flush_System_Clipboard (Runtime);
   Files.Interaction.Paste_Text
     (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path),
      Files.Application.Window_System.Clipboard_Text (As_Window (Runtime.Handle)), Result);
end Paste_System_Text;
