separate (Files.Application.Windows)
procedure Paste_System_Text (Runtime : in out Runtime_Window) is
   Result : Files.Interaction.Interaction_Result;

   --  The clipboard's text, "" when it holds none.
   function Held return String is
   begin
      return Glfw.Windows.Clipboard.Get (As_Window (Runtime.Handle));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note_Event_Loop (Swallowed);
         return "";
   end Held;
begin
   --  What a key before this one in the same step copied goes there first.
   Flush_System_Clipboard (Runtime);
   Files.Interaction.Paste_Text (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Held, Result);
end Paste_System_Text;
