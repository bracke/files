separate (Files.Controller)
function Paste_Text
  (Model : in out Files.Model.Window_Model;
   Text  : String)
   return Controller_Result
is
   --  No name, path or search is near this long; a clipboard may hold a book.
   Longest : constant := 8_192;

   --  Text as one line: the line breaks at its ends gone, one inside it (and
   --  a tab) a space, any other control character left out.
   function One_Line return String is
      First  : Natural := Text'First;
      Last   : Natural := Text'Last;
      Result : Unbounded_String;

      function Breaks (Item : Character) return Boolean is (Item in ASCII.CR | ASCII.LF);
   begin
      while First <= Last and then Breaks (Text (First)) loop
         First := First + 1;
      end loop;
      while Last >= First and then Breaks (Text (Last)) loop
         Last := Last - 1;
      end loop;
      if Last - First >= Longest then
         Last := First + Guikit.Utf8.Editing.Boundary_At_Or_Before (Text (First .. Last), Longest) - 1;
      end if;
      for Index in First .. Last loop
         if Text (Index) = ASCII.HT or else Text (Index) = ASCII.LF
           or else (Text (Index) = ASCII.CR and then not (Index < Last and then Text (Index + 1) = ASCII.LF))
         then
            Append (Result, ' ');
         elsif Text (Index) >= ' ' and then Text (Index) /= ASCII.DEL then
            Append (Result, Text (Index));
         end if;
      end loop;
      return To_String (Result);
   end One_Line;
begin
   if Files.Model.Focus (Model) = Files.UI_Types.Focus_None
     or else not Guikit.Utf8.Is_Valid (Text)
     or else (Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input
              and then Files.Model.Settings_Pane.Focused_Kind (Model) not in Guikit.Settings_Panel.Text)
     or else (Files.Model.Focus (Model) = Files.UI_Types.Focus_Regexp_Helper
              and then not Files.Model.Regexp_Helper.In_Text (Model))
   then
      return Make_Result (Controller_Ignored);
   end if;
   return Append_Focused_Text (Model, One_Line);
end Paste_Text;
