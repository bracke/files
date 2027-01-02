with Ada.Strings.Unbounded;
with Hostkit.Process;

package body Files.Application.Web_Pages is

   function Open (Address : String) return Boolean is
      Program   : Ada.Strings.Unbounded.Unbounded_String;
      Arguments : Hostkit.String_Vectors.Vector;
   begin
      --  The scheme's type is by what a Linux desktop finds the browser.
      if not Hostkit.Process.Default_Opener ("x-scheme-handler/https", Address, Program, Arguments) then
         return False;
      end if;
      --  Windows' opener would read the address again as a command line, in
      --  which an & ends a command.
      return
        (if Hostkit.Process.Is_Shell_Start (Ada.Strings.Unbounded.To_String (Program), Arguments)
         then Hostkit.Process.Open_Native (Address)
         else Hostkit.Process.Launch (Ada.Strings.Unbounded.To_String (Program), Arguments));
   end Open;

end Files.Application.Web_Pages;
