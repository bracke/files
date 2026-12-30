with Files.Model.Regexp_Helper;
with Files.Overlays.Regexp_Helper;
separate (Files.Application.Windows.Smoke.Drive_Settings_Keys)
procedure Check_Regexp_Helper is

   --  Whether the frame on the screen has Text in it.
   function On_Screen (Text : String) return Boolean is
     (for some Command of Runtime.Shown_Frame.Overlay_Text => To_String (Command.Text) = Text);

begin
   Files.Overlays.Regexp_Helper.Open (Runtime.Model, "", Is_Expression => False);
   Render_Window (Runtime);
   Expect (Files.Model.Regexp_Helper.In_Text (Runtime.Model));
   for Letters in 1 .. 3 loop
      --  As after a rest: nothing else has the window drawn again.
      Runtime.Present_Grace := 0;
      Press (Guikit.Input.Key_X, Typed => "x");
      Expect (On_Screen ([1 .. Letters => 'x']));
   end loop;
   Press (Guikit.Input.Key_Escape);
   Expect (not Files.Model.Regexp_Helper.Is_Open (Runtime.Model));
end Check_Regexp_Helper;
